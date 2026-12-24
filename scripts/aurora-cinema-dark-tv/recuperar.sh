#!/usr/bin/env bash
set -Eeuo pipefail

tv="${1:?Informe a TV no formato IP:porta}"
package=com.gathin.tvhome.aurora.dark.live
activity="$package/com.gathin.tvhome.MainActivity"
provider="content://$package.theme"
url='https://github.com/itps10/cleanyourtv/releases/download/aurora-cinema-dark-tv/Aurora_Philco_Dark_TV.zip'
package_sha='1df718753d0174d513c183c2e9f7302e9fe4db8ac533de7ba2472d44fe9ecca8'
step='Verificar o Termux'
trap 'printf "Falhou na etapa: %s\n" "$step" >&2' ERR

for tool in adb curl unzip sha256sum cmp timeout; do
  command -v "$tool" >/dev/null || { printf 'Falta o comando %s no Termux.\n' "$tool" >&2; exit 1; }
done

step='Conectar à Philco'
printf '\n[1/4] Conectando à Philco (%s)...\n' "$tv"
timeout 15s adb connect "$tv"
target=(adb -s "$tv")
state=$(timeout 10s "${target[@]}" get-state 2>/dev/null || true)
if [[ "$state" != device ]]; then
  adb devices -l
  echo 'A conexão ADB precisa aparecer como device. Confira o IP na TV e aceite a depuração se for solicitada.'
  exit 1
fi
model=$("${target[@]}" shell getprop ro.product.model | tr -d '\r' | tr '_' ' ')
if [[ "$model" != 'AI PONT' ]]; then
  printf 'O IP respondeu como %s. O instalador espera a Philco AI PONT.\n' "$model" >&2
  exit 1
fi

step='Preparar o Aurora e aplicar seu tema'
echo '[2/4] Conferindo o Aurora e o tema...'
work_dir=$(mktemp -d)
remote_dir=
cleanup() {
  if [[ -n "$remote_dir" ]]; then
    "${target[@]}" shell rm -f "$remote_dir/config.json" "$remote_dir/montanhas.jpg" >/dev/null 2>&1 || true
    "${target[@]}" shell rmdir "$remote_dir" >/dev/null 2>&1 || true
  fi
  rm -rf -- "$work_dir"
}
trap cleanup EXIT
curl -fLsS --retry 2 --connect-timeout 15 --max-time 75 "$url" -o "$work_dir/pacote.zip"
printf '%s  %s\n' "$package_sha" "$work_dir/pacote.zip" | sha256sum -c -
unzip -q "$work_dir/pacote.zip" -d "$work_dir"
cd "$work_dir/Aurora_Philco_Dark_TV"
installed=$("${target[@]}" shell pm path "$package" | tr -d '\r' || true)
if [[ "$installed" != package:* ]]; then
  "${target[@]}" install -r ./aurora-cinema-dark-tv.apk
else
  echo 'O Aurora Dark TV já está instalado. Reaplicando o tema.'
fi
remote_dir=$("${target[@]}" shell mktemp -d /data/local/tmp/aurora-reparo.XXXXXX | tr -d '\r')
[[ "$remote_dir" =~ ^/data/local/tmp/aurora-reparo\.[[:alnum:]]+$ ]]
for asset in config.json montanhas.jpg; do
  uri="$provider/$asset"
  if [[ "$asset" == montanhas.jpg ]]; then uri="$provider/wallpaper.jpg"; fi
  "${target[@]}" push "$asset" "$remote_dir/$asset"
  "${target[@]}" shell "content write --uri $uri < $remote_dir/$asset"
  "${target[@]}" exec-out content read --uri "$uri" > "$work_dir/verificado"
  cmp -s "$asset" "$work_dir/verificado"
done

step='Definir o botão Home'
echo '[3/4] Definindo o Aurora no botão Home...'
user_id=$("${target[@]}" shell am get-current-user | tr -d '\r')
[[ "$user_id" =~ ^[0-9]+$ ]] || user_id=0
resolve_home() {
  "${target[@]}" shell cmd package resolve-activity --brief --user "$user_id" \
    -a android.intent.action.MAIN -c android.intent.category.HOME | tr -d '\r' | tail -n 1
}
if [[ "$(resolve_home)" != "$package/"* ]]; then
  "${target[@]}" shell cmd package set-home-activity --user "$user_id" "$activity" || true
fi
if [[ "$(resolve_home)" != "$package/"* ]]; then
  "${target[@]}" shell cmd role add-role-holder --user "$user_id" android.app.role.HOME "$package" || true
fi
home=$(resolve_home)
printf 'Home selecionado: %s\n' "$home"

step='Abrir o Aurora na tela'
echo '[4/4] Abrindo o Aurora diretamente...'
"${target[@]}" shell am force-stop --user "$user_id" "$package"
result=$("${target[@]}" shell am start -W --user "$user_id" -n "$activity")
printf '%s\n' "$result"
[[ "$result" == *"Status: ok"* ]]
foreground=$("${target[@]}" shell dumpsys activity activities | tr -d '\r' | awk '/mResumedActivity|topResumedActivity/ { print; exit }')
if [[ -n "$foreground" ]]; then printf 'Tela em primeiro plano: %s\n' "$foreground"; fi
if [[ "$home" != "$package/"* ]]; then
  echo 'O Aurora abriu. A Philco ainda não confirmou o Aurora como tela padrão.'
  exit 1
fi
if [[ -n "$foreground" && "$foreground" != *"$package/"* ]]; then
  echo 'O Home está configurado, mas outra tela ficou em primeiro plano.'
  exit 1
fi
echo 'Aurora Dark TV aberto e confirmado como tela inicial padrão.'
