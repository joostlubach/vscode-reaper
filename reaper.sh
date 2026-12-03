#!/bin/sh
# Usage: reaper.sh <pid inside the app>
# Waits for the app to quit, then stops every process macOS still attributes to it.

main() {
  app_pid=$(find_app_pid "$1")
  [ -n "$app_pid" ] || exit 0

  # One watcher per app instance, even with many windows / reloads.
  lock="${TMPDIR:-/tmp}/reaper.$app_pid"
  mkdir "$lock" 2>/dev/null || exit 0
  trap 'rmdir "$lock"' EXIT

  while kill -0 "$app_pid" 2>/dev/null; do sleep 1; done
  sleep 0.5

  pids=$(leftover_pids "$app_pid" | grep -vx -e "$$" -e "$app_pid" | killable)
  [ -n "$pids" ] || exit 0

  for pid in $pids; do
    log "TERM $pid $(ps -o command= -p "$pid")"
  done
  kill -TERM $pids 2>/dev/null
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    any_alive $pids || break
    sleep 0.5
  done

  for pid in $pids; do
    kill -0 "$pid" 2>/dev/null || continue
    log "KILL $pid $(ps -o command= -p "$pid")"
    kill -KILL "$pid" 2>/dev/null
  done
  exit 0
}

# Keeps only our own, non-system processes. Killing system XPC services that macOS
# attributes to the app (e.g. SetStoreUpdateService) can hang the whole UI.
killable() {
  while read -r pid; do
    [ "$(ps -o uid= -p "$pid" | tr -d ' ')" = "$(id -u)" ] || continue
    case "$(ps -o comm= -p "$pid")" in
      /System/*|/usr/*|/bin/*|/sbin/*|/Library/Apple/*|*.xpc/*) log "skip $pid $(ps -o comm= -p "$pid")" ;;
      ?*) echo "$pid" ;;
    esac
  done
}

any_alive() {
  for pid in "$@"; do
    kill -0 "$pid" 2>/dev/null && return 0
  done
  return 1
}

log() {
  echo "$(date '+%F %T') $*" >> "$HOME/Library/Logs/reaper.log"
}

# Walks up the process tree to the topmost process inside the same .app bundle.
find_app_pid() {
  pid=$1
  bundle=$(ps -o comm= -p "$pid" | sed 's#\.app/.*#.app/#')
  [ -n "$bundle" ] || return

  while :; do
    parent=$(ps -o ppid= -p "$pid" | tr -d ' ')
    case "$(ps -o comm= -p "$parent")" in
      "$bundle"*) pid=$parent ;;
      *) break ;;
    esac
  done
  echo "$pid"
}

# Reads the app's coalition members from Launch Services, as the Dock sees them.
leftover_pids() {
  lsappinfo list | awk -v pid="$1" '
    /^ *[0-9]+\) / { found = 0 }
    index($0, "pid = " pid " ") { found = 1 }
    found && /coalition:/ {
      if (match($0, /\{[^}]*\}/)) print_numbers(substr($0, RSTART, RLENGTH))
      if (match($0, /relatedCoalitionPIDs: \([^)]*\)/)) print_numbers(substr($0, RSTART, RLENGTH))
      exit
    }
    function print_numbers(s,   n, parts, i) {
      n = split(s, parts, /[^0-9]+/)
      for (i = 1; i <= n; i++) if (parts[i] != "") print parts[i]
    }
  '
}

main "$@"
