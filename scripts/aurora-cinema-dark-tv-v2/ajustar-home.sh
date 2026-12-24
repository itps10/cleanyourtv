#!/usr/bin/env bash
set -Eeuo pipefail

tv="${1:?Informe o endereço ADB da TV no formato IP:porta}"
aurora=com.gathin.tvhome.aurora.dark.live.v2
activity="$aurora/com.gathin.tvhome.MainActivity"
service="$aurora/com.gathin.tvhome.HomeKeyService"
short_service="$aurora/.HomeKeyService"
theme="content://$aurora.theme/config.json"
stage='conectar à Philco'
trap 'printf "Falha ao %s.\n" "$stage" >&2' ERR

command -v adb >/dev/null || { echo 'O ADB precisa estar instalado no Termux.'; exit 1; }
if ! command -v jq >/dev/null; then
  echo 'Instalando o leitor de configuração jq no Termux...'
  pkg install -y jq
fi
adb connect "$tv"
target=(adb -s "$tv")
if [[ "$("${target[@]}" get-state)" != device ]]; then
  echo 'Autorize a depuração na TV e execute novamente.'
  exit 1
fi
user_id=$("${target[@]}" shell am get-current-user | tr -d '\r')
[[ "$user_id" =~ ^[0-9]+$ ]]
"${target[@]}" shell pm path --user "$user_id" "$aurora" | tr -d '\r' | grep '^package:'

front_component() {
  "${target[@]}" shell dumpsys activity activities | tr -d '\r' |
    awk '/topResumedActivity|mResumedActivity/ && !found {
      for (i=1;i<=NF;i++) if ($i ~ /^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)+\/[.A-Za-z0-9_$]+$/) {print $i; found=1; break}
    }'
}
system_home_package() {
  local candidate="$1" matches
  [[ "$candidate" =~ ^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)+$ ]] || return 1
  [[ "$candidate" != com.gathin.tvhome.* ]] || return 1
  matches=$("${target[@]}" shell pm list packages -s --user "$user_id" "$candidate" | tr -d '\r')
  grep -Fxq "package:$candidate" <<< "$matches" || return 1
  matches=$("${target[@]}" shell cmd package query-activities --brief --user "$user_id" \
    -a android.intent.action.MAIN -c android.intent.category.HOME -p "$candidate" | tr -d '\r')
  grep -Fq "$candidate/" <<< "$matches"
}

stage='identificar a tela inicial que o controle abre'
echo 'Na TV, aperte Home e deixe a tela original aberta. Depois, pressione Enter aqui.'
read -r
current=$(front_component)
stock=${current%%/*}
if ! system_home_package "$stock"; then
  echo "Tela em primeiro plano: ${current:-indisponível}."
  echo 'A tela original não foi identificada como launcher do sistema. Nenhuma configuração da Philco foi alterada.'
  exit 1
fi
printf 'Tela original identificada: %s\n' "$stock"

stage='guardar a configuração atual'
backup=$(mktemp -d "$HOME/aurora-home-backup.XXXXXX")
"${target[@]}" exec-out content read --uri "$theme" > "$backup/config.json"
jq -e 'type == "object"' "$backup/config.json" >/dev/null
"${target[@]}" shell settings --user "$user_id" get secure enabled_accessibility_services | tr -d '\r' > "$backup/acessibilidade.txt"
"${target[@]}" shell settings --user "$user_id" get secure accessibility_enabled | tr -d '\r' > "$backup/acessibilidade-ativa.txt"
"${target[@]}" shell cmd package resolve-activity --brief --user "$user_id" \
  -a android.intent.action.MAIN -c android.intent.category.HOME | tr -d '\r' > "$backup/home.txt"

stage='aplicar o redirecionamento do Home'
jq --arg stock "$stock" '.stock_home_redirect = $stock | .key_filter = false' \
  "$backup/config.json" > "$backup/config-novo.json"
remote=$("${target[@]}" shell mktemp /data/local/tmp/aurora-home.XXXXXX | tr -d '\r')
[[ "$remote" =~ ^/data/local/tmp/aurora-home\.[[:alnum:]]+$ ]]
trap '"${target[@]}" shell rm -f "$remote" >/dev/null 2>&1 || true' EXIT
"${target[@]}" push "$backup/config-novo.json" "$remote"
"${target[@]}" shell "content write --uri $theme < $remote"
"${target[@]}" exec-out content read --uri "$theme" > "$backup/config-verificado.json"
cmp "$backup/config-novo.json" "$backup/config-verificado.json"

stage='ativar o serviço Home do Aurora'
saved=$(cat "$backup/acessibilidade.txt")
[[ "$saved" != null ]] || saved=
other_services=$(awk -v full="$service" -v short="$short_service" 'BEGIN {FS=":"}
  {for(i=1;i<=NF;i++) if($i!="" && $i!=full && $i!=short) {if (count++) printf ":"; printf "%s", $i}}' <<< "$saved")
merged="${other_services:+$other_services:}$service"
[[ "$merged" =~ ^[A-Za-z0-9_./:\$-]+$ ]]
if [[ ":$saved:" == *":$service:"* || ":$saved:" == *":$short_service:"* ]]; then
  "${target[@]}" shell "settings --user $user_id put secure enabled_accessibility_services '$other_services'"
fi
"${target[@]}" shell am force-stop --user "$user_id" "$aurora"
"${target[@]}" shell cmd package set-home-activity --user "$user_id" "$activity" || true
"${target[@]}" shell am start -W --user "$user_id" -n "$activity"
"${target[@]}" shell settings --user "$user_id" put secure enabled_accessibility_services "$merged"
"${target[@]}" shell settings --user "$user_id" put secure accessibility_enabled 1
active=$("${target[@]}" shell settings --user "$user_id" get secure enabled_accessibility_services | tr -d '\r')
[[ ":$active:" == *":$service:"* || ":$active:" == *":$short_service:"* ]]
printf 'Backup da configuração: %s\n' "$backup"

stage='testar o botão físico Home'
echo 'Abra qualquer app na TV, aperte o botão físico Home e, quando a tela estabilizar, pressione Enter aqui.'
read -r
current=$(front_component)
if [[ "$current" == "$aurora/"* ]]; then
  echo 'Botão físico Home confirmado: Aurora Cinema Dark TV.'
else
  printf 'O botão Home abriu: %s\n' "${current:-indisponível}"
  echo 'A Philco ainda não confirmou o redirecionamento. Envie esta saída.'
  exit 1
fi
