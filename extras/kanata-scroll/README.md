# Omarchy smooth scroll

Global inertial mouse-wheel scrolling using [Kanata](https://github.com/jtroo/kanata). No Hyprland submap or mouse emulation command per keypress.

| Shortcut (left Alt) | Action |
|---|---|
| Alt + J | Scroll down |
| Alt + K | Scroll up |
| Alt + H | Scroll left |
| Alt + L | Scroll right |

Works with physical key positions (EN/RU). Scroll events target the area under the pointer, not necessarily the focused window. Smoothness depends on the application.

## Install

On Omarchy / Arch Linux with systemd, download and inspect the standalone script as a normal user:

```bash
curl -fL https://raw.githubusercontent.com/Snowfedya/omarchy/kanata-smooth-scroll/extras/kanata-scroll/install.sh -o install.sh
less install.sh
bash install.sh test
bash install.sh install
```

The test lasts 60 seconds. Install uses sudo for system changes and yay for kanata-bin if needed. A Kanata build supporting mwheel-accel is required; the script checks configuration syntax before activating the service. Remove any previous Alt+H/J/K/L bindings in Hyprland yourself. Existing conflicting remapper services must be disabled or merged manually. Do not run two keyboard remappers on the same device.

## Manage

```bash
bash install.sh status
sudo systemctl stop kanata-scroll.service
sudo systemctl start kanata-scroll.service
journalctl -u kanata-scroll.service -b
bash install.sh uninstall
```

Uninstall preserves the Kanata package and /etc/kanata/scroll.kbd. The installer refuses to overwrite different existing configuration or service files. The service runs as root to access input devices.

To change speed, edit /etc/kanata/scroll.kbd with sudoedit, validate with `kanata --check --cfg /etc/kanata/scroll.kbd`, then restart the service. The default configuration uses the values 3, 1200, 1.15, 0.93. If you customize the configuration, reinstall will refuse to overwrite it.

Emergency stop: physical left Ctrl + Space + Esc (Kanata exit chord); systemd may restart the service after failure, so use systemctl stop for persistent shutdown.

## Limitations

The initial configuration was tried interactively on Omarchy 4.6 by the user. The installer itself has been checked for Bash syntax and basic CLI behavior, but has not been integration-tested on a second real Omarchy machine. Test before enabling autostart. The left Alt modifier may need to be released and pressed again after scrolling to use a normal Alt shortcut. This is a standalone community customization, not an official Omarchy plugin.
