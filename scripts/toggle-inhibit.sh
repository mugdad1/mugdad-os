#!/usr/bin/env bash
set -euo pipefail

# Bar button that keeps the machine awake. It holds a logind "block" inhibitor,
# so a closed lid or the idle timer cannot suspend the laptop while a long job
# runs (a multi-hour disk wipe, a render, a compile). Click again to release.
#
# The pid file lives in XDG_RUNTIME_DIR: it is per-user, is cleared on logout,
# and a stale entry is rejected with kill -0 before it is trusted.

PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/waybar-inhibit-${USER:-user}.pid"
WHO="waybar-inhibit"

is_running() {
    if [[ -f $PIDFILE ]]; then
        local pid
        pid=$(<"$PIDFILE") || true
        if [[ -n ${pid:-} ]] && kill -0 "$pid" 2>/dev/null; then
            return 0
        fi
    fi
    pgrep -f -- "--who=$WHO" >/dev/null 2>&1
}

start() {
    # nohup execs systemd-inhibit in place, so $! is its real pid. The inhibitor
    # has to outlive this script, hence the detach plus a disown.
    nohup systemd-inhibit \
        --what=sleep:idle \
        --who="$WHO" \
        --why="Kept awake from the bar" \
        --mode=block \
        sleep infinity >/dev/null 2>&1 &
    echo $! >"$PIDFILE"
    disown 2>/dev/null || true
}

stop() {
    pkill -f -- "--who=$WHO" >/dev/null 2>&1 || true
    rm -f "$PIDFILE"
}

case "${1:-}" in
toggle)
    if is_running; then
        stop
    else
        start
    fi
    ;;
status)
    if is_running; then
        printf '{"text": "\uf0f4", "class": "active", "alt": "sleep blocked"}\n'
    else
        printf '{"text": "\uf186", "class": "inactive", "alt": "sleep allowed"}\n'
    fi
    ;;
*)
    echo "Usage: toggle-inhibit toggle | status" >&2
    exit 1
    ;;
esac
