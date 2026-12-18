#!/usr/bin/env bash
set -euo pipefail
# Multi-engine web search via rofi

QUERY=$(rofi -dmenu -p "Search" -theme-str 'inputbar { children: [prompt, entry]; }')
[ -z "$QUERY" ] && exit 0

# SearXNG first, DuckDuckGo second — mirrors the address bar default in
# modules/home/apps/browser.nix (his ask 2026-10-15: sear, not ddg).
ENGINE=$(echo -e "SearXNG\nDuckDuckGo\nNixOS Packages\nFreeTube" | rofi -dmenu -p "Engine" -theme-str 'inputbar { children: [prompt, entry]; }')
[ -z "$ENGINE" ] && exit 0

ENCODED=$(python3 -c "import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1]))" "$QUERY")

case "$ENGINE" in
    # Back on grandpa since 2026-12-06 (hosts/grandpa/searxng.nix); asus
    # hosted it from 2026-11-18 until the web stack moved back.
    "SearXNG") xdg-open "http://100.92.132.38:8888/search?q=$ENCODED" ;;
    "DuckDuckGo") xdg-open "https://duckduckgo.com/?q=$ENCODED" ;;
    "NixOS Packages") xdg-open "https://search.nixos.org/packages?query=$ENCODED" ;;
    "FreeTube")
        # FreeTube lives in modules/home/apps/gui.nix, which lean hosts skip.
        if command -v freetube > /dev/null 2>&1; then
            freetube "https://www.youtube.com/results?search_query=$ENCODED" &
        else
            xdg-open "https://www.youtube.com/results?search_query=$ENCODED"
        fi
        ;;
esac
