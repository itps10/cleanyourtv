#!/usr/bin/env bash
set -euo pipefail

raw='https://raw.githubusercontent.com/itps10/cleanyourtv/aurora-lg-webos'
target_address=${1:-}
mode=${2:-instalar}
if [[ ! "$target_address" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}(:[0-9]{1,5})?$ || ! "$mode" =~ ^(instalar|restaurar)$ ]]; then
  printf 'Uso: bash %s IP_DO_MI_TV_STICK [restaurar]\n' "$0" >&2
  exit 1
fi
if [[ "$target_address" != *:* ]]; then
  target_address="$target_address:5555"
fi
if ! command -v adb >/dev/null; then
  pkg install -y android-tools
fi

adb connect "$target_address"
target=(adb -s "$target_address")
if [[ $("${target[@]}" get-state 2>/dev/null) != device ]]; then
  printf '%s\n' 'Autorize a depuração no Mi TV Stick e rode de novo.' >&2
  exit 1
fi

manufacturer=$("${target[@]}" shell getprop ro.product.manufacturer | tr -d '\r')
model=$("${target[@]}" shell getprop ro.product.model | tr -d '\r')
device=$("${target[@]}" shell getprop ro.product.device | tr -d '\r')
sdk=$("${target[@]}" shell getprop ro.build.version.sdk | tr -d '\r')
if [[ "${manufacturer,,}" != *xiaomi* || ! "${model,,} ${device,,}" =~ (stick|mitv.aesp|aquaman|dangal) || ! "$sdk" =~ ^[0-9]+$ ]] || (( sdk < 26 )); then
  printf 'Alvo não confirmado como Xiaomi TV Stick compatível: %s %s (%s, SDK %s).\n' "$manufacturer" "$model" "$device" "$sdk" >&2
  exit 1
fi

launcher='com.gathin.tvhome.aurora.dark.full'
activity="$launcher/com.gathin.tvhome.MainActivity"
provider="content://$launcher.theme"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/aurora-mi-stick"
state_file="$state_dir/${target_address//:/_}.home"
install -d -m 700 "$state_dir"

current_home() {
  "${target[@]}" shell cmd package resolve-activity --brief --user 0 -a android.intent.action.MAIN -c android.intent.category.HOME |
    tr -d '\r' | tail -n 1
}

normalize_component() {
  local name=$1 package class
  package=${name%%/*}
  class=${name#*/}
  if [[ "$class" == .* ]]; then
    class="$package$class"
  fi
  printf '%s/%s' "$package" "$class"
}

set_home() {
  local component=$1 selected
  "${target[@]}" shell cmd package set-home-activity --user 0 "$component"
  selected=$(current_home)
  if [[ "$(normalize_component "$selected")" != "$(normalize_component "$component")" ]]; then
    printf 'O Android resolveu o Home como %s.\n' "$selected" >&2
    return 1
  fi
}

if [[ "$mode" == restaurar ]]; then
  if [[ ! -s "$state_file" ]]; then
    printf '%s\n' 'O launcher anterior não foi registrado neste Termux.' >&2
    exit 1
  fi
  previous_home=$(cat "$state_file")
  set_home "$previous_home"
  "${target[@]}" shell input keyevent KEYCODE_HOME
  printf '%s\n' 'Home anterior restaurado.'
  exit
fi

previous_home=$(current_home)
if [[ "$previous_home" =~ ^[a-zA-Z0-9._]+/[a-zA-Z0-9._]+$ && "$previous_home" != "$launcher/"* && "$previous_home" != android/* ]]; then
  printf '%s\n' "$previous_home" > "$state_file"
fi

work=$(mktemp -d)
remote_dir="/data/local/tmp/aurora-stick-$$"
cleanup() {
  "${target[@]}" shell rm -f "$remote_dir/config.json" "$remote_dir/wallpaper.jpg" >/dev/null 2>&1 || true
  "${target[@]}" shell rmdir "$remote_dir" >/dev/null 2>&1 || true
  rm -rf -- "$work"
}
trap cleanup EXIT
curl -fsSL --retry 2 "$raw/mi-tv-stick/aurora-cinema-dark-2.apk" -o "$work/aurora.apk"
curl -fsSL --retry 2 "$raw/mi-tv-stick/config.json" -o "$work/config.json"
curl -fsSL --retry 2 "$raw/webos/app/assets/montanhas.jpg" -o "$work/wallpaper.jpg"

"${target[@]}" install -r "$work/aurora.apk"
"${target[@]}" shell mkdir "$remote_dir"
for file in config.json wallpaper.jpg; do
  "${target[@]}" push "$work/$file" "$remote_dir/$file"
  "${target[@]}" shell "content write --uri $provider/$file < $remote_dir/$file"
  if ! cmp -s "$work/$file" <("${target[@]}" exec-out content read --uri "$provider/$file"); then
    printf 'O Stick não confirmou o arquivo %s.\n' "$file" >&2
    exit 1
  fi
done
"${target[@]}" shell am force-stop "$launcher"
launch_output=$("${target[@]}" shell am start -W -n "$activity")
printf '%s\n' "$launch_output"
if [[ "$launch_output" != *'Status: ok'* ]]; then
  printf '%s\n' 'O Stick não confirmou a abertura do Aurora.' >&2
  exit 1
fi

if set_home "$activity"; then
  "${target[@]}" shell input keyevent KEYCODE_HOME
  printf '%s\n' 'O Mi TV Stick confirmou o Aurora como Home.'
else
  printf '%s\n' 'O Aurora abriu, mas o Stick não confirmou a troca do Home.' >&2
  exit 1
fi
