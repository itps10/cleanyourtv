#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
tv="${1:?Informe o endereco ADB da TV no formato IP:porta}"
launcher="com.gathin.tvhome.aurora.dark.live"
activity="$launcher/com.gathin.tvhome.MainActivity"
provider="content://$launcher.theme"
remote_dir="/data/local/tmp/aurora-philco-$$"

command -v adb >/dev/null || { echo "ADB ausente. No Termux, execute: pkg install android-tools"; exit 1; }

adb connect "$tv"
target=(adb -s "$tv")
if [[ "$("${target[@]}" get-state 2>/dev/null)" != "device" ]]; then
  echo "Autorize a depuração na Philco e execute o script novamente."
  exit 1
fi

model="$("${target[@]}" shell getprop ro.product.model | tr -d '\r' | tr '_' ' ')"
if [[ "$model" != "AI PONT" ]]; then
  echo "O IP respondeu com o modelo $model. A instalação deve rodar na Philco AI PONT."
  exit 1
fi

"${target[@]}" install -r ./aurora-cinema-dark-tv.apk
"${target[@]}" shell mkdir "$remote_dir"
trap '"${target[@]}" shell rm -f "$remote_dir/config.json" "$remote_dir/montanhas.jpg" >/dev/null 2>&1 || true; "${target[@]}" shell rmdir "$remote_dir" >/dev/null 2>&1 || true' EXIT

"${target[@]}" push ./config.json "$remote_dir/config.json"
"${target[@]}" shell "content write --uri $provider/config.json < $remote_dir/config.json"
"${target[@]}" push ./montanhas.jpg "$remote_dir/montanhas.jpg"
"${target[@]}" shell "content write --uri $provider/wallpaper.jpg < $remote_dir/montanhas.jpg"
if ! cmp -s ./montanhas.jpg <("${target[@]}" exec-out content read --uri "$provider/wallpaper.jpg") ||
   ! cmp -s ./config.json <("${target[@]}" exec-out content read --uri "$provider/config.json"); then
  echo "Não foi possível verificar o tema gravado no Aurora. Confira a conexão ADB."
  exit 1
fi

"${target[@]}" shell am force-stop "$launcher"
launch_output="$("${target[@]}" shell am start -W -n "$activity")"
printf '%s\n' "$launch_output"
if [[ "$launch_output" != *"Status: ok"* ]]; then
  echo "O Android não confirmou a abertura do Aurora. Confira a mensagem acima."
  exit 1
fi

user_id=$("${target[@]}" shell am get-current-user | tr -d '\r')
[[ "$user_id" =~ ^[0-9]+$ ]] || user_id=0
home_component() {
  "${target[@]}" shell cmd package resolve-activity --brief --user "$user_id" \
    -a android.intent.action.MAIN -c android.intent.category.HOME | tr -d '\r' | tail -n 1
}
"${target[@]}" shell cmd package set-home-activity --user "$user_id" "$activity" || true
if [[ "$(home_component)" != "$launcher/"* ]]; then
  "${target[@]}" shell cmd role add-role-holder --user "$user_id" android.app.role.HOME "$launcher" || true
fi
if [[ "$(home_component)" != "$launcher/"* ]]; then
  echo "A TV não confirmou o Aurora como início padrão. Escolha Aurora Cinema Dark TV na tela de aplicativos padrão da Philco."
  exit 1
fi
"${target[@]}" shell input keyevent KEYCODE_HOME
echo "Aurora Cinema Dark TV confirmado como tela inicial padrão."
