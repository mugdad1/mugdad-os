#!/usr/bin/env bash
set -euo pipefail

red='#cc241d'
green='#98971a'
blue='#458588'
yellow='#d79921'
gray='#a89984'

shutdown="<span color='${red}'>󰐥</span>"
reboot="<span color='${green}'>󰜉</span>"
lock="<span color='${blue}'>󰌾</span>"
suspend="<span color='${yellow}'>󰤄</span>"
logout="<span color='${gray}'>󰍃</span>"
quit="<span color='${gray}'>✘</span>"

yes="<span color='${green}'>✔</span>"
no="<span color='${red}'>✘</span>"

theme="$HOME/.config/rofi/powermenu-theme.rasi"

# Shared by the Hyprland and Cinnamon sessions. XDG_CURRENT_DESKTOP is
# exported by the greetd session wrappers (modules/desktop/services.nix).
is_hyprland() {
    [[ ${XDG_CURRENT_DESKTOP:-} == *Hyprland* ]]
}

do_lock() {
    if is_hyprland; then
        hyprlock
    else
        cinnamon-screensaver-command --lock
    fi
}

rofi_cmd() {
    rofi -dmenu -theme "${theme}" -markup-rows
}

run_rofi() {
    echo -e "$shutdown\n$reboot\n$lock\n$suspend\n$logout\n$quit" | rofi_cmd
}

confirm_cmd() {
    rofi -theme-str 'window {width: 200px;}' \
        -theme-str 'listview { columns: 2; }' \
        -dmenu -theme "${theme}" -markup-rows
}

rofi_confirm() {
    echo -e "$yes\n$no" | confirm_cmd
}

run_cmd() {
    selected="$(rofi_confirm)"
    if [[ "$selected" == "$yes" ]]; then
        if [[ $1 == '--shutdown' ]]; then
            systemctl poweroff
        elif [[ $1 == '--reboot' ]]; then
            systemctl reboot
        elif [[ $1 == '--suspend' ]]; then
            do_lock &
            systemctl suspend
        elif [[ $1 == '--logout' ]]; then
            if is_hyprland; then
                hyprctl dispatch 'hl.dsp.exit()'
            else
                cinnamon-session-quit --logout
            fi
        fi
    else
        exit 0
    fi
}

chosen="$(run_rofi)"
case ${chosen} in
    "$shutdown")
        run_cmd --shutdown
        ;;
    "$reboot")
        run_cmd --reboot
        ;;
    "$lock")
        do_lock
        ;;
    "$suspend")
        sleep 0.1
        run_cmd --suspend
        ;;
    "$logout")
        run_cmd --logout
        ;;
    "$quit")
        exit 0
        ;;
esac
