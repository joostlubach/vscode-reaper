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

  while kill -0 "$app_pid" 2>/dev/null; do sleep 3; done
  sleep 1

  pids=$(leftover_pids "$app_pid" | grep -vx -e "$$" -e "$app_pid")
  [ -n "$pids" ] || exit 0

  kill -TERM $pids 2>/dev/null
  sleep 5
  kill -KILL $pids 2>/dev/null
  exit 0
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
