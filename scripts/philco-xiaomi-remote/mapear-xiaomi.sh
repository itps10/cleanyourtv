#!/usr/bin/env bash
set -euo pipefail

tv="${1:?Informe IP:porta da Philco}"
command -v adb >/dev/null
command -v timeout >/dev/null
timeout 15s adb connect "$tv"
target=(adb -s "$tv")
if [[ "$(timeout 8s "${target[@]}" get-state 2>/dev/null)" != device ]]; then
  echo 'A Philco precisa aparecer como device autorizado no ADB.'
  exit 1
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
timeout 8s "${target[@]}" shell -n getevent -p > "$work/devices" 2>&1 || true
nodes=$(awk '
  /add device .*\/dev\/input\/event[0-9]+/ { node=$NF }
  tolower($0) ~ /name:.*xiaomi rc/ && node ~ /^\/dev\/input\/event[0-9]+$/ {print node}
' "$work/devices" | sort -u)
if [[ -z "$nodes" ]]; then
  echo 'O leitor de eventos não encontrou um nó chamado XIAOMI RC.'
  if grep -qiE 'permission denied|operation not permitted' "$work/devices"; then
    echo 'A Philco restringiu a leitura de um ou mais dispositivos.'
  fi
  echo 'Nenhum botão foi atribuído. A lista do Android indica:'
  timeout 8s "${target[@]}" shell -n dumpsys input | grep -Eim 5 'xiaomi rc' || true
  exit 1
fi
printf 'Dispositivos de entrada do Xiaomi:\n%s\n' "$nodes"

# Uma assinatura inclui a origem, o tipo, o código e o valor do evento.
# EV_KEY com valor 1 é o início de uma pressão. Para D-pad em eixos, usamos
# somente os dois eixos HAT e ignoramos a volta ao centro (valor 0).
read_events() {
  awk -v nodes="$nodes" '
  BEGIN { n=split(nodes, names, "\n"); for (i=1; i<=n; i++) wanted[names[i]]=1 }
  NF >= 4 {
    node=$(NF-3); sub(/:$/, "", node)
    kind=tolower($(NF-2)); code=tolower($(NF-1)); value=tolower($NF); sub(/\r$/, "", value)
    if (node in wanted && ((kind=="0001" && value=="00000001") ||
        (kind=="0003" && (code=="0010" || code=="0011") && value!="00000000"))) {
      print node, kind, code, value
      fflush()
    }
  }'
}

labels=(CIMA BAIXO ESQUERDA DIREITA OK VOLTAR)
keys=(KEYCODE_DPAD_UP KEYCODE_DPAD_DOWN KEYCODE_DPAD_LEFT KEYCODE_DPAD_RIGHT KEYCODE_DPAD_CENTER KEYCODE_BACK)
declare -A mapping=()
echo 'Desligue o Bluetooth do S24. Durante cada captura, use somente o controle Xiaomi.'
for i in "${!labels[@]}"; do
  printf '\nPara %s, pressione Enter no Termux e espere o aviso AGORA.\n' "${labels[i]}"
  read -r
  timeout 5s "${target[@]}" shell -n getevent -t > "$work/event" 2>&1 &
  capture=$!
  sleep 0.3
  printf 'AGORA: pressione %s uma vez no Xiaomi.\n' "${labels[i]}"
  wait "$capture" || true

  mapfile -t signatures < <(read_events < "$work/event" | sort -u)
  if ((${#signatures[@]} != 1)); then
    echo 'A Philco não entregou um evento único de tecla ou D-pad para este botão.'
    awk -v nodes="$nodes" '
      BEGIN {n=split(nodes,a,"\n");for(i=1;i<=n;i++) wanted[a[i]]=1}
      NF>=4 {d=$(NF-3);sub(/:$/,"",d);if ((d in wanted) && $(NF-2)!="0000") print}
    ' "$work/event" | head -8 || true
    if grep -qiE 'permission denied|operation not permitted' "$work/event"; then
      echo 'A leitura ADB dos eventos foi restringida.'
    fi
    continue
  fi
  signature=${signatures[0]}
  if [[ -n "${mapping[$signature]:-}" ]]; then
    echo 'O mesmo evento já foi atribuído a outro botão. O mapa ficou ambíguo.'
    exit 1
  fi
  mapping[$signature]=${keys[i]}
  printf '%s → %s\n' "${labels[i]}" "$signature"
done

if ((${#mapping[@]} == 0)); then
  echo 'Nenhum botão do Xiaomi gerou um evento utilizável. Ainda não há código para remapear.'
  exit 1
fi
printf '\nBotões identificados: %s de %s.\n' "${#mapping[@]}" "${#labels[@]}"
printf 'Testar o mapa agora na Philco enquanto o Termux fica aberto? [s/N] '
read -r answer
if [[ "$answer" != [Ss] ]]; then exit 0; fi

echo 'Teste ativo. Use o Xiaomi. Para parar, pressione Ctrl+C no Termux.'
"${target[@]}" shell -n getevent -t | read_events | while IFS= read -r signature; do
  key=${mapping[$signature]:-}
  if [[ -n "$key" ]]; then "${target[@]}" shell -n input keyevent "$key"; fi
done
