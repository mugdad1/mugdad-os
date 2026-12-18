#!/usr/bin/env bash
set -euo pipefail

wallpaper_dir="$HOME/Pictures/wallpapers"
wallpaper="$wallpaper_dir/wallpaper"

mkdir -p "$wallpaper_dir"
# A fresh install has the assets but no symlink yet; the picker/random scripts
# swap it later, so home-manager must not own this file.
if [[ ! -e "$wallpaper" ]]; then
    ln -sf "$wallpaper_dir/others/nixos.png" "$wallpaper"
fi

# Start awww daemon if not running
if ! pgrep -x awww-daemon > /dev/null; then
    awww-daemon --no-cache &

    # Wait until the daemon is ready, but do not hang forever if it failed.
    ready=false
    for _ in $(seq 1 50); do
        if awww query > /dev/null 2>&1; then
            ready=true
            break
        fi
        sleep 0.1
    done
    if [[ $ready != true ]]; then
        echo "init-wallpaper: awww-daemon did not come up" >&2
        exit 1
    fi
fi

# Set wallpaper
awww img -t none "$wallpaper" &
