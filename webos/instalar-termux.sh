#!/usr/bin/env bash
set -euo pipefail

base_url='https://raw.githubusercontent.com/itps10/cleanyourtv/aurora-lg-webos/webos'
tv_ip=${1:-}
if [[ -z "$tv_ip" ]]; then
  read -r -p 'IP da LG exibido no Developer Mode: ' tv_ip
fi
if [[ ! "$tv_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
  printf '%s\n' 'Informe o IPv4 exibido na TV.' >&2
  exit 1
fi

if ! command -v ssh >/dev/null || ! command -v curl >/dev/null; then
  pkg install -y openssh curl
fi

key="$HOME/.ssh/lg-webos.key"
install -d -m 700 "$HOME/.ssh"
tmp_dir=$(mktemp -d)
trap 'rm -rf -- "$tmp_dir"' EXIT

if [[ ! -s "$key" ]]; then
  printf '%s\n' 'Baixando a chave da LG. Deixe o Key Server ligado.'
  (umask 077; curl -fsS --connect-timeout 5 "http://$tv_ip:9991/webos_rsa" -o "$tmp_dir/lg-webos.key")
  grep -q '^-----BEGIN .*PRIVATE KEY-----$' "$tmp_dir/lg-webos.key"
  install -m 600 "$tmp_dir/lg-webos.key" "$key"
fi

curl -fsSL --retry 2 "$base_url/aurora-cinema-lg.ipk" -o "$tmp_dir/aurora-cinema-lg.ipk"
ssh_options=(
  -T -p 9922 -o ConnectTimeout=8 -o IdentitiesOnly=yes
  -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa
  -o ControlMaster=auto -o ControlPersist=10m -o "ControlPath=$HOME/.ssh/aurora-lg-%C"
  -i "$key"
)
target="prisoner@$tv_ip"
ipk="$tmp_dir/aurora-cinema-lg.ipk"
remote_ipk='/media/developer/temp/aurora-cinema-lg.ipk'

printf '%s\n' '1/3 Conectando à LG. Digite a passphrase se o SSH pedir.'
identity=$(ssh "${ssh_options[@]}" "$target" id)
if [[ "$identity" != uid=* ]]; then
  printf '%s\n' 'O SSH não confirmou a sessão na LG.' >&2
  exit 1
fi
printf '%s\n' 'SSH conectado.'

printf '%s\n' '2/3 Enviando o Aurora Cinema.'
local_size=$(wc -c < "$ipk" | tr -d '[:space:]')
remote_size=$(ssh "${ssh_options[@]}" "$target" "mkdir -p /media/developer/temp && cat > '$remote_ipk' && wc -c < '$remote_ipk'" < "$ipk" | tr -d '[:space:]')
if [[ "$remote_size" != "$local_size" ]]; then
  printf 'Transferência incompleta. A TV recebeu %s de %s bytes.\n' "${remote_size:-0}" "$local_size" >&2
  exit 1
fi
printf 'Pacote recebido. %s bytes.\n' "$local_size"

printf '%s\n' '3/3 Instalando no webOS. Aguarde até 25 segundos.'
install_request=$(cat <<'REMOTE'
/usr/bin/luna-send-pub -i luna://com.webos.appInstallService/dev/install '{"id":"com.ares.defaultName","ipkUrl":"/media/developer/temp/aurora-cinema-lg.ipk","subscribe":true}'
REMOTE
)
# O luna-send interativo encerra ao receber EOF na entrada.
if ! timeout 25s ssh "${ssh_options[@]}" "$target" "$install_request" < <(sleep 20) | tee "$tmp_dir/luna.log"; then
  printf '%s\n' 'Verificando o registro do app na LG.'
fi

list_request="/usr/bin/luna-send-pub -n 1 -f luna://com.webos.applicationManager/dev/listApps '{}'"
if grep -Eiq '"state"[[:space:]]*:[[:space:]]*"(installed|success)"' "$tmp_dir/luna.log" ||
   timeout 8s ssh "${ssh_options[@]}" "$target" "$list_request" < <(sleep 5) | grep -q 'br[.]igortv[.]aurora'; then
  printf '%s\n' 'Aurora Cinema instalado. Abra o app pelo Home da LG.'
else
  printf '%s\n' 'A LG não confirmou a instalação. Confira a resposta do webOS acima.' >&2
  exit 1
fi
