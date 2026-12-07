#!/usr/bin/env bash
set -euo pipefail

unit=kanata-scroll.service
conf=/etc/kanata/scroll.kbd
unitfile=/etc/systemd/system/$unit
mode=${1:-install}
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage() { printf '%s\n' 'Usage: bash install.sh [install|test|status|uninstall]' 'test: try scrolling for 60 seconds; uninstall: remove service, keep configuration'; }
case "$mode" in
  -h|--help|help) usage; exit 0 ;;
  install|test|status|uninstall) ;;
  *) usage >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || die 'Too many arguments.'
[[ "$mode" != status ]] || { systemctl status "$unit" --no-pager; exit; }
[[ $EUID -ne 0 ]] || die 'Run as your regular user, not with sudo; the script requests sudo when needed.'
command -v pacman >/dev/null && command -v systemctl >/dev/null || die 'Arch Linux / Omarchy with systemd required.'
command -v sudo >/dev/null || die 'sudo is required.'

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cat > "$work/scroll.kbd" <<'KBD'
(defcfg
  process-unmapped-keys yes
)
(defsrc lalt h j k l)
(defalias
  alt-scroll (multi lalt (layer-while-held scroll))
  sd (multi (release-key lalt) (mwheel-accel-down 3 1200 1.15 0.93))
  su (multi (release-key lalt) (mwheel-accel-up 3 1200 1.15 0.93))
  sl (multi (release-key lalt) (mwheel-accel-left 3 1200 1.15 0.93))
  sr (multi (release-key lalt) (mwheel-accel-right 3 1200 1.15 0.93))
)
(deflayer base @alt-scroll _ _ _ _)
(deflayer scroll _ @sl @sd @su @sr)
KBD
cat > "$work/$unit" <<'UNIT'
[Unit]
Description=Kanata Global Smooth Scrolling
After=systemd-udevd.service

[Service]
Type=simple
ExecStartPre=/usr/bin/modprobe uinput
ExecStart=/usr/bin/kanata --no-wait --cfg /etc/kanata/scroll.kbd
Restart=on-failure
RestartSec=3

[Install]
WantedBy=multi-user.target
UNIT

sudo -v
if [[ "$mode" == uninstall ]]; then
  if [[ -e "$unitfile" || -L "$unitfile" ]]; then
    [[ ! -L "$unitfile" ]] && sudo cmp -s "$work/$unit" "$unitfile" || die 'Different service file; refusing to remove it.'
    sudo systemctl disable --now "$unit"
    sudo rm -- "$unitfile"
    sudo systemctl daemon-reload
  fi
  printf 'Service removed (if present). Kept %s and the Kanata package.\n' "$conf"
  exit 0
fi

for other in keyd.service kanata.service; do
  if systemctl is-active --quiet "$other" || systemctl is-enabled --quiet "$other" 2>/dev/null; then
    die "Conflicting service $other is active or enabled. Disable it or merge the configuration manually."
  fi
done
if systemctl is-active --quiet "$unit"; then
  [[ "$mode" == install ]] || die "Stop $unit before testing."
elif pgrep -x kanata >/dev/null; then
  die 'Kanata is already running. Stop the other instance first.'
fi

if [[ ! -x /usr/bin/kanata ]]; then
  command -v yay >/dev/null || die 'Install Kanata with your preferred package manager, then rerun.'
  yay -S --needed kanata-bin
fi
[[ -x /usr/bin/kanata ]] || die 'Kanata binary not found at /usr/bin/kanata.'
/usr/bin/kanata --check --cfg "$work/scroll.kbd"
if [[ "$mode" == test ]]; then
  sudo modprobe uinput
  printf 'Try Left Alt + H/J/K/L for 60 seconds. Ctrl+C stops the test.\n'
  rc=0
  sudo timeout --kill-after=5s 60s /usr/bin/kanata --no-wait --cfg "$work/scroll.kbd" || rc=$?
  [[ $rc == 0 || $rc == 124 ]] || exit "$rc"
  exit 0
fi

for target in "$conf" "$unitfile"; do
  if [[ -e "$target" || -L "$target" ]]; then
    [[ ! -L "$target" ]] && sudo cmp -s "$work/$(basename "$target")" "$target" || die "Existing $target differs; refusing to overwrite it."
  fi
done
# Only create missing files. Keep any pre-existing, identical files on failure.
new_conf=0; new_unit=0; started=0
rollback() {
  rc=$?
  trap - ERR
  if (( started )); then sudo systemctl disable --now "$unit" || true; fi
  if (( new_unit )); then sudo rm -f -- "$unitfile" || true; fi
  if (( new_conf )); then sudo rm -f -- "$conf" || true; fi
  sudo systemctl daemon-reload || true
  exit "$rc"
}
trap rollback ERR
if [[ ! -e "$conf" ]]; then
  sudo install -Dm644 "$work/scroll.kbd" "$conf"; new_conf=1
fi
if [[ ! -e "$unitfile" ]]; then
  sudo install -Dm644 "$work/$unit" "$unitfile"; new_unit=1
fi
sudo systemctl daemon-reload
if ! systemctl is-active --quiet "$unit"; then
  started=1
  sudo systemctl start "$unit"
  sleep 2
  systemctl is-active --quiet "$unit"
fi
sudo systemctl enable "$unit"
trap - ERR
printf 'Installed. Left Alt + H/J/K/L scrolls under the pointer.\n'
printf 'Disable: sudo systemctl disable --now %s\n' "$unit"
