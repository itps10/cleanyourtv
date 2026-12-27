#!/usr/bin/env bash
set -euo pipefail
umask 077

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/aurora-lg"
log_file="$state_dir/monitor.log"
pid_file="$state_dir/monitor.pid"
key="$HOME/.ssh/lg-webos.key"

log() {
  printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*"
}

watch_tv() {
  local tv_ip=$1 misses=3 opened=0 response
  local request="/usr/bin/luna-send-pub -n 1 luna://com.webos.applicationManager/launch '{\"id\":\"br.igortv.aurora\"}'"
  local ssh_options=(
    -T -p 9922 -o BatchMode=yes -o ConnectTimeout=4 -o IdentitiesOnly=yes
    -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa
    -o StrictHostKeyChecking=yes -i "$key"
  )
  trap 'exit 0' HUP INT TERM
  trap 'ssh-agent -k >/dev/null 2>&1 || true; rm -f -- "$pid_file"' EXIT
  log "Monitor ativo. Aguardando a LG em $tv_ip."

  while :; do
    if timeout 2s bash -c 'exec 3<>"/dev/tcp/$1/9922"' bash "$tv_ip" 2>/dev/null; then
      misses=0
      if (( ! opened )); then
        if response=$(timeout 9s ssh "${ssh_options[@]}" "prisoner@$tv_ip" "$request" < <(sleep 6) 2>&1) &&
           grep -Eq '"returnValue"[[:space:]]*:[[:space:]]*true' <<< "$response"; then
          log 'A LG confirmou a abertura do Aurora.'
          opened=1
        else
          log "Aguardando o webOS aceitar a abertura. ${response:-Sem resposta.}"
          sleep 10
        fi
      fi
    elif (( misses < 3 )); then
      misses=$((misses + 1))
      if (( misses == 3 )); then
        log 'LG fora da rede. Aguardando o próximo início.'
        opened=0
      fi
    fi
    sleep 4
  done
}

if [[ ${1:-} == '_watch' ]]; then
  watch_tv "$2"
  exit
fi

if ! command -v flock >/dev/null; then
  pkg install -y util-linux
fi
mkdir -p "$state_dir"
exec 9>"$state_dir/monitor.lock"

case "${1:-}" in
  start)
    tv_ip=${2:-}
    if [[ ! "$tv_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
      printf 'Uso: bash %s start IP_DA_LG\n' "$0" >&2
      exit 1
    fi
    if ! flock -n 9; then
      printf '%s\n' 'O monitor já está ativo.'
      exit
    fi
    if [[ ! -s "$key" ]]; then
      printf '%s\n' 'Conecte a LG pelo instalador do Aurora antes de iniciar o monitor.' >&2
      exit 1
    fi
    eval "$(ssh-agent -s 9>&-)" >/dev/null
    if ! ssh-add "$key"; then
      ssh-agent -k >/dev/null
      exit 1
    fi
    if command -v termux-wake-lock >/dev/null; then
      termux-wake-lock || printf '%s\n' 'O Termux não conseguiu ativar o wake lock.'
    fi
    nohup bash "$0" _watch "$tv_ip" </dev/null >"$log_file" 2>&1 &
    printf '%s\n' "$!" > "$pid_file"
    printf '%s\n' 'Monitor iniciado em segundo plano. Se a LG já estiver ligada, ele tenta abrir o Aurora agora.'
    ;;
  status)
    if flock -n 9; then
      printf '%s\n' 'Monitor parado.'
    else
      printf '%s\n' 'Monitor ativo.'
    fi
    if [[ -f "$log_file" ]]; then
      tail -n 8 "$log_file"
    fi
    ;;
  stop)
    if flock -n 9; then
      printf '%s\n' 'Monitor já está parado.'
      exit
    fi
    if [[ -s "$pid_file" ]]; then
      kill "$(cat "$pid_file")"
      printf '%s\n' 'Parando o monitor.'
    fi
    ;;
  *)
    printf 'Uso: bash %s {start IP_DA_LG|status|stop}\n' "$0" >&2
    exit 1
    ;;
esac
