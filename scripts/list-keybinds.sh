#!/usr/bin/env bash
# Read-only keybind cheatsheet, built from the `-- @bind ...` comments that
# modules/home/desktop/hyprland/binds.nix writes next to each hl.bind call.
set -euo pipefail

config="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprland.lua"

if [ ! -f "${config}" ]; then
    echo "Hyprland config not found: ${config}" >&2
    exit 1
fi

mapfile -t entries < <(sed -n 's/.*-- @bind[[:space:]]*//p' "${config}")

if [ "${#entries[@]}" -eq 0 ]; then
    echo "No keybind annotations found in ${config}" >&2
    exit 1
fi

if command -v rofi > /dev/null 2>&1; then
    printf '%s\n' "${entries[@]}" |
        rofi -dmenu -i -no-custom -p "Keybinds" \
            -mesg "mugdad-os keybinds (read-only)"
else
    printf '%s\n' "${entries[@]}"
fi
