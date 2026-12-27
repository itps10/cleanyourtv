#!/usr/bin/env bash
set -euo pipefail

tv="${1:?Informe o endereço ADB no formato IP:porta}"
address="${2:?Informe o endereço Bluetooth do controle Xiaomi}"
[[ "$address" =~ ^[[:xdigit:]]{2}(:[[:xdigit:]]{2}){5}$ ]]
command -v adb >/dev/null
command -v timeout >/dev/null
timeout 15s adb connect "$tv"
adb_tv=(adb -s "$tv")
if [[ "$(timeout 10s "${adb_tv[@]}" get-state 2>/dev/null)" != device ]]; then
  echo 'A Philco não respondeu como dispositivo ADB autorizado.'
  exit 1
fi
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
echo 'Deixe a Philco ligada e o Bluetooth do S24 desligado.'
echo 'Pressione Enter aqui para iniciar. Quando aparecer AGORA, aperte apenas as setas e OK do Xiaomi.'
read -r

stamp=$("${adb_tv[@]}" shell date '+%m-%d %H:%M:%S.000' | tr -d '\r' || true)
timeout 10s "${adb_tv[@]}" shell getevent -lt > "$work/eventos" 2> "$work/erro-eventos" &
capture=$!
sleep 0.5
echo 'AGORA: aperte as setas e OK do Xiaomi durante 8 segundos.'
wait "$capture" || true

timeout 15s "${adb_tv[@]}" shell dumpsys bluetooth_manager > "$work/bluetooth" 2>/dev/null || true
timeout 15s "${adb_tv[@]}" shell dumpsys input > "$work/input" 2>/dev/null || true
echo
echo '=== XIAOMI NA PILHA BLUETOOTH ==='
suffix="${address: -5}"
awk -v address="$address" -v suffix="$suffix" '
BEGIN { IGNORECASE=1; full=toupper(address); last=toupper(suffix) }
{
  up=toupper($0)
  if (index(up, "XIAOMI RC") || index(up, full) || (index(up, "XX:XX") && index(up,last))) {
    print
    if (++n == 10) exit
  }
}
END { if (!n) print "Sem linha identificável para o Xiaomi neste relatório." }' "$work/bluetooth"
echo
echo '=== XIAOMI COMO DISPOSITIVO DE ENTRADA ==='
grep -Eim 8 'xiaomi rc' "$work/input" || echo 'O nome XIAOMI RC não apareceu na lista de dispositivos de entrada.'
echo
echo '=== TECLAS DURANTE O TESTE ==='
if grep -Eq 'EV_KEY.*DOWN' "$work/eventos"; then
  grep -Em 14 'EV_KEY.*DOWN' "$work/eventos"
elif grep -qiE 'permission denied|operation not permitted' "$work/eventos" "$work/erro-eventos"; then
  echo 'O Android limitou a leitura dos eventos. Este teste de teclas ficou inconclusivo.'
else
  echo 'Nenhuma tecla chegou ao leitor durante o teste.'
fi
if [[ -n "$stamp" ]]; then
  timeout 10s "${adb_tv[@]}" logcat -d -T "$stamp" > "$work/log" 2>/dev/null || true
  echo
  echo '=== LOGS RECENTES DO PERFIL DE CONTROLE ==='
  grep -Ei 'HidHostService|btif_hh|BTA_HH|HOGP' "$work/log" | tail -n 12 || true
fi
