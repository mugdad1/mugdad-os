#!/usr/bin/env bash
# Send a command to the Forge server on asus over RCON.
#
#   mc list
#   mc "say hello"
#   mc "whitelist add Steve"
#   mc "op Steve"
#   mc "save-all"
#   mc "stop"
#
# Credentials live outside the repo in ~/.config/minecraft/rcon.env:
#   MC_RCON_HOST=100.92.54.61
#   MC_RCON_PORT=25575
#   MC_RCON_PASSWORD=...
set -euo pipefail

CONF="${MC_RCON_CONF:-$HOME/.config/minecraft/rcon.env}"

if [[ ! -r "$CONF" ]]; then
    echo "mc: missing $CONF (need MC_RCON_PASSWORD; see the header of this script)" >&2
    exit 1
fi

# shellcheck disable=SC1090
source "$CONF"

host="${MC_RCON_HOST:-100.92.54.61}"
port="${MC_RCON_PORT:-25575}"

if [[ -z "${MC_RCON_PASSWORD:-}" ]]; then
    echo "mc: MC_RCON_PASSWORD is empty in $CONF" >&2
    exit 1
fi

if [[ $# -eq 0 ]]; then
    echo "usage: mc <command...>" >&2
    echo "  e.g. mc list | mc \"say hi\" | mc \"whitelist add <name>\"" >&2
    exit 2
fi

exec mcrcon -H "$host" -P "$port" -p "$MC_RCON_PASSWORD" "$@"
