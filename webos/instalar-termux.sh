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
remote_install=$(cat <<'REMOTE'
mkdir -p /media/developer/temp &&
cat > /media/developer/temp/aurora-cinema-lg.ipk &&
luna-send-pub -i luna://com.webos.appInstallService/dev/install '{"id":"com.ares.defaultName","ipkUrl":"/media/developer/temp/aurora-cinema-lg.ipk","subscribe":true}'
REMOTE
)

printf '%s\n' 'Digite a passphrase da TV se o SSH pedir.' 'Quando aparecer installed, abra Aurora Cinema no Home da LG. Se o log continuar aberto, pressione Ctrl+C.'
ssh "${ssh_options[@]}" "prisoner@$tv_ip" "$remote_install" < "$tmp_dir/aurora-cinema-lg.ipk"
