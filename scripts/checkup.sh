#!/usr/bin/env bash
# checkup.sh — one-shot health sweep of the home servers (grandpa, asus),
# printed as findings. Sections tied to hardware a host lacks (the backup disk,
# blocky, Docker) detect that and say so instead of failing.
#
#     checkup          # everything, tldr-style: only problems are loud
#     checkup -v       # also print the OK lines
#
# Built 2026-10-16 on his word ("check on him between times" + the tailscale
# stop that nobody noticed + the sdb SMART reading). Every section here has
# already bitten once:
#   * tailscaled active but the node STOPPED — a green systemctl meant nothing,
#     so the check is the interface + backend state, not the unit.
#   * the backup disk was pinned as /dev/sdb — its SMART trend is watched, and
#     pinning by name later watched the wrong drive (see the disks section).
#   * one watcher arm only — two arms starve each other on the shared cursor.
#   * repos shared between two hosts — ahead/behind both matter.
#
# Exit: 0 = all clean, 1 = at least one FAIL line (so it can gate a timer).
set -u

VERBOSE=0
[ "${1:-}" = "-v" ] && VERBOSE=1

FAIL=0
ok() {
    [ "$VERBOSE" = 1 ] && printf '  ok    %s\n' "$*"
    return 0
}
bad() {
    printf '  FAIL  %s\n' "$*"
    FAIL=1
}
note() { printf '  ...   %s\n' "$*"; }

# ── units ───────────────────────────────────────────────────────────────────
FAILED_UNITS=$(systemctl list-units --failed --no-legend --plain 2> /dev/null | awk '{print $1}' | tr '\n' ' ')
if [ -n "$FAILED_UNITS" ]; then bad "failed units: $FAILED_UNITS"; else ok "no failed units"; fi

# Core units only. The WhatsApp units (whatsapp-bridge / whatsapp-watcher)
# went with the "no more whatsapp" removal on 2026-10-23. tailscaled and
# blocky stay: both have bitten, and an active unit proving nothing was
# learned the hard way (2026-10-16 -- backend stopped, unit green).
for u in tailscaled blocky; do
    if systemctl is-active --quiet "$u" 2> /dev/null; then
        ok "unit $u active"
    else bad "unit $u not active"; fi
done

# Timers — only ones this host actually INSTALLED. backup-daily.timer left with
# the 240GB on 2026-10-16 (row 106); demanding it here made checkup FAIL by
# design on a healthy box.
TIMERS=""
systemctl list-unit-files backup-daily.timer --no-legend 2> /dev/null | grep -q '^backup' && TIMERS="backup-daily.timer"
for t in $TIMERS; do
    if systemctl is-active --quiet "$t" 2> /dev/null; then
        ok "timer $t active"
    else bad "timer $t not active"; fi
done

# ── containers (docker may legitimately be absent — grandpa-style posture) ──
if command -v docker > /dev/null 2>&1 && docker info > /dev/null 2>&1; then
    DOWN=$(docker ps -a --filter 'status=exited' --filter 'status=created' \
        --filter 'status=dead' --filter 'status=restarting' \
        --format '{{.Names}}' 2> /dev/null | tr '\n' ' ')
    if [ -n "$DOWN" ]; then bad "containers not running: $DOWN"; else ok "all containers running"; fi
fi

# ── disks ───────────────────────────────────────────────────────────────────
while read -r USE MNT; do
    if [ "${USE%\%}" -ge 90 ]; then
        bad "disk $MNT at $USE"
    else ok "disk $MNT at $USE"; fi
done < <(df -h --output=pcent,target -x tmpfs -x devtmpfs -x overlay -x efivarfs 2> /dev/null |
    tail -n +2 | awk '{gsub(/^ +/,"",$1); print $1, $2}')

# SMART of the BACKUP disk — found by what it IS (the fs mounted on
# /srv/backup), NEVER by a hard-coded sdX: after the 2026-10-16 reboot the
# names swapped (ADATA went sdb→sda, the system disk took sdb), and the old
# "/dev/sdb" check silently started watching the SYSTEM drive — visible only
# as attr5 mysteriously "dropping" 45→0, which no SMART counter ever does.
# sudo -n: this box's sudo is passwordless. But WHICH sudo matters: after the
# 2026-10-20 13:01 rebuild the bare `sudo` on PATH resolved to
# /run/current-system/sw/bin/sudo, a plain store symlink WITHOUT the setuid
# bit, and every privileged call died with "must be owned by uid 0 and have
# the setuid bit set". The setuid binary is /run/wrappers/bin/sudo (the wiki
# gotcha from row 132, hit again). The check then read the disk's SMART
# verdict as "unreadable" on a perfectly healthy ADATA -- a FAIL on a healthy
# box, the same class of lie as the efivarfs one (row 143). So: prefer the
# wrapper, fall back to bare sudo.
SUDO=""
for s_cand in /run/wrappers/bin/sudo "$(command -v sudo 2> /dev/null)"; do
    if [ -n "$s_cand" ] && [ -x "$s_cand" ]; then
        SUDO="$s_cand"
        break
    fi
done
[ -n "$SUDO" ] || SUDO="sudo"
BKPART=$(findmnt -no SOURCE /srv/backup 2> /dev/null | head -1)
if [ -n "$BKPART" ] && [ -b "$BKPART" ]; then
    PK=$(lsblk -no pkname "$BKPART" 2> /dev/null | head -1)
    if [ -n "$PK" ]; then BKDISK="/dev/$PK"; else BKDISK="$BKPART"; fi
    IDENT=$(lsblk -ndo MODEL,SERIAL "$BKDISK" 2> /dev/null | xargs)
    H=$("$SUDO" -n smartctl -H "$BKDISK" 2> /dev/null | awk -F: '/result/{print $2}')
    if echo "$H" | grep -qi PASSED; then
        ok "backup disk $BKDISK ($IDENT): SMART PASSED"
    else bad "backup disk $BKDISK ($IDENT): SMART verdict:${H:- unreadable}"; fi
    # attr 5 / 1 / 160 raw — trend is the story, and the marker is per DRIVE:
    # attr 5 counts reallocations the platters already had when we got them,
    # and attr 1 is vendor-encoded (on WD it starts at a lifetime count, not
    # zero). Keying by serial means a swapped disk never inherits the old
    # disk's numbers; the WD went in 2026-12-08 and read 1=15, 5=0, 160=0.
    read -r A1 A5 A160 <<< "$("$SUDO" -n smartctl -A "$BKDISK" 2> /dev/null |
        awk '/^ *1 /{r1=$NF} /^ *5 /{r5=$NF} /^ *160 /{r160=$NF} END{print r1+0, r5+0, r160+0}')"
    SERIAL=$(lsblk -ndo SERIAL "$BKDISK" 2> /dev/null | xargs)
    MODEL=$(lsblk -ndo MODEL "$BKDISK" 2> /dev/null | xargs)
    case "${SERIAL:-$MODEL}" in
        2G3020002085 | ADATA*SP550*)
            B1=0 B5=45 B160=0 BNOTE="ADATA SP550, 2026-10-16"
            ;;
        WD-WXHY07421148 | *WD800BEVS*)
            B1=15 B5=0 B160=0 BNOTE="WD800BEVS, 2026-12-08"
            ;;
        *)
            B1="" BNOTE=""
            ;;
    esac
    if [ -z "$B1" ]; then
        note "backup disk ${SERIAL:-$MODEL} has no SMART baseline yet (attr1=$A1 attr5=$A5 attr160=$A160) — add its serial to checkup after the first run"
    else
        if [ "$A1" -gt "$B1" ] || [ "$A160" -gt "$B160" ]; then
            bad "backup disk read errors creeping: attr1=$A1 attr160=$A160 (baseline $B1/$B160, $BNOTE)"
        else ok "backup disk read errors flat: attr1=$A1 attr160=$A160"; fi
        if [ "$A5" -gt "$B5" ]; then
            note "backup disk attr5 moved: $A5 (baseline $B5, $BNOTE) — watch it, replace on fast growth"
        else ok "backup disk attr5=$A5 (baseline $B5, $BNOTE)"; fi
    fi
elif grep -q '/srv/backup' /etc/fstab 2> /dev/null; then
    # Configured but not mounted = a REAL failure (the failure mode this check
    # was born for). Only reach here if fstab still wants the disk.
    bad "nothing mounted at /srv/backup — the backup disk is GONE (check lsblk for name swaps)"
else
    # fstab does not configure it at all: the disk moved to grandpa (2026-10-16).
    # An empty leftover mount-point directory must not scream.
    note "/srv/backup not configured on this host — backup-disk checks skipped"
fi

# ── DNS: three separate truths, each probed directly (2026-10-16: the old
#    check tested ONLY 127.0.0.1 and called it "DNS ok" while the house side
#    was invisible — he called it a lie, correctly) ──────────────────────────
# 1) this box's own resolver (blocky, 127.0.0.1)
L=$(dig +short +time=3 +tries=1 github.com @127.0.0.1 2> /dev/null | head -1)
if [ -n "$L" ]; then
    ok "blocky (127.0.0.1, this box's resolver) -> $L"
else bad "blocky NOT answering on 127.0.0.1"; fi

# 2) the HOUSE's DNS = the router (this box never serves the LAN; a house
#    device that cannot resolve starts HERE). The router is the default
#    gateway, so derive it instead of hard-coding one network's address;
#    HOUSE_DNS overrides if the router has a separate DNS host.
GW=$(ip -4 route show default 2> /dev/null | awk '{print $3; exit}')
HOUSE_DNS="${HOUSE_DNS:-${GW:-192.168.8.1}}"
R=$(dig +short +time=3 +tries=1 github.com @"$HOUSE_DNS" 2> /dev/null | head -1)
if [ -n "$R" ]; then
    ok "router $HOUSE_DNS (the house's DNS) -> $R"
else bad "ROUTER $HOUSE_DNS NOT ANSWERING — the house has no DNS"; fi

# 3) the box must not serve DNS beyond the house and the tailnet. blocky
#    deliberately binds 0.0.0.0:53 (the house router points its DNS at this
#    box, and the tailnet needs it), so the boundary is the FIREWALL, not the
#    bind. :53 may be accepted only on tailscale0 and the LAN uplink.
#
#    Do NOT probe the LAN address from here to test this: a packet to our own
#    LAN IP is answered by local delivery and never enters the INPUT chain,
#    so it always succeeds and cannot reveal exposure. Read the rules that
#    actually enforce it instead.
SUDO_FW=""
for s_cand in /run/wrappers/bin/sudo "$(command -v sudo 2> /dev/null)"; do
    if [ -n "$s_cand" ] && [ -x "$s_cand" ]; then
        SUDO_FW="$s_cand"
        break
    fi
done
[ -n "$SUDO_FW" ] || SUDO_FW="sudo"
LAN_IF=$(ip -4 route show default 2> /dev/null | awk '{print $5; exit}')
[ -n "$LAN_IF" ] || LAN_IF="__no_lan__"
FW53=$("$SUDO_FW" -n iptables -S nixos-fw 2> /dev/null |
    grep -E -- '--dport 53( |$)' | grep -v -e '-i tailscale0 ' -e "-i ${LAN_IF} " || true)
if [ -n "$FW53" ]; then
    bad "port 53 accepted beyond the LAN ($LAN_IF) and tailnet — DNS is exposed:"
    printf '%s\n' "$FW53" | sed 's/^/        /'
else
    ok "port 53 accepted on the LAN ($LAN_IF) and tailscale0 only"
fi

# ── tailscale: the UNIT being active proves nothing (2026-10-16: active but
#    BackendState=Stopped, no tailscale0) ─────────────────────────────────────
if [ -d /sys/class/net/tailscale0 ]; then
    TS=$(tailscale status 2>&1 | head -1)
    case "$TS" in
        "Tailscale is stopped"* | *"Logged out"*) bad "tailscale0 exists but: $TS" ;;
        *) ok "tailscale: $TS" ;;
    esac
else
    bad "tailscale0 missing — node is DOWN (sudo tailscale up --accept-dns=false)"
fi

# ── repos (two hosts share them: pull before push, always) ──────────────────
for R in "$HOME/projects/wiki" "$HOME/mugdad-os"; do
    [ -d "$R/.git" ] || continue
    # Compare against the real remote: without a fetch, a host that has not
    # pulled lately reports "ahead N" for commits that were pushed days ago
    # (grandpa did exactly that: "ahead 6", all already on origin).
    FETCHED=1
    GIT_TERMINAL_PROMPT=0 timeout 15 git -C "$R" fetch --quiet --prune 2> /dev/null || {
        FETCHED=0
        note "$(basename "$R"): fetch failed — remote unreachable, not judging ahead/behind"
    }
    S=$(git -C "$R" status -sb 2> /dev/null | head -1)
    if [ "$FETCHED" = 0 ]; then
        # No credentials on the servers, by design: the commits go over a
        # bundle. A host that cannot fetch is not a broken host.
        note "$(basename "$R"): $S — local only, remote unreachable"
    else
        case "$S" in
            *"ahead "*) bad "$(basename "$R"): local commits not pushed — $S" ;;
            *"behind "*) bad "$(basename "$R"): behind remote — git pull first — $S" ;;
            *) ok "$(basename "$R"): $S" ;;
        esac
    fi
    D=$(git -C "$R" status --porcelain 2> /dev/null | head -1)
    [ -n "$D" ] && note "$(basename "$R"): uncommitted changes present"
done

echo
if [ "$FAIL" = 1 ]; then echo "RESULT: FAIL (see lines above)"; else echo "RESULT: all clean"; fi
exit "$FAIL"
