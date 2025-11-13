#!/bin/bash

# check if the script is running as root
if [ "$(id -u)" -ne 0 ]; then
  echo "this script must be running as root - exiting"
  exit 1
fi

# update repository and upgrade packages
apt update && apt upgrade -y

# install packages
snap install --classic code
snap install thonny

# uninstall gnome-initial-setup
apt remove --autoremove gnome-initial-setup -y

# uninstall zenity to fix file saving
apt purge zenity

# initialise maintenance scripts
CLEARACCOUNT_SCRIPT='#!/bin/bash
user=$1
rm -fr "/home/$user"'

CLEARACCOUNTS_SCRIPT='#!/bin/bash
set -euo pipefail

LOG_FILE="/var/log/clearaccounts.log"
mkdir -p "$(dirname "$LOG_FILE")"

DAYS_LIMIT=120
SECONDS_LIMIT=$(( DAYS_LIMIT * 86400 ))

epoch_now=$(date +%s)

for dir in /home/*; do
  [[ -d "$dir" ]] || continue

  user="${dir##*/}"
  [[ "$user" == "*" ]] && continue
  [[ "$user" == "secsuperuser" ]] && continue
  [[ "$user" == "egallen@SEC.local" ]] && continue

  line=$(last -F -- "$user" 2>/dev/null | grep "login screen" | head -n1 || true)
  if [[ -z "$line" ]]; then
    timestamp="$(date +"%d-%m-%Y %H:%M:%S")"
    echo "$timestamp ERROR: no login screen record found for $user" >> "$LOG_FILE"
    continue
  fi

  collapsed=$(echo "$line" | tr -s " ")
  date=$(echo "$collapsed" | awk '\''{ for(i=5;i<=9;i++) printf "%s%s", $i, (i<9?" ":""); }'\'')
  if [[ -z "$date" ]]; then
    timestamp="$(date +"%d-%m-%Y %H:%M:%S")"
    echo "$timestamp ERROR: could not extract timestamp from $line" >> "$LOG_FILE"
    continue
  fi

  if ! epoch_last=$(date -d "$date" +%s 2>/dev/null); then
    timestamp="$(date +"%d-%m-%Y %H:%M:%S")"
    echo "$timestamp ERROR: failed to parse date $date for $user" >> "$LOG_FILE"
    continue
  fi

  seconds_passed=$(( epoch_now - epoch_last ))

  timestamp="$(date +"%d-%m-%Y %H:%M:%S")"
  echo "$timestamp INFO: user=$user seconds_passed=$seconds_passed days_passed=$(( seconds_passed / 86400 ))" >> "$LOG_FILE"

  if (( seconds_passed > SECONDS_LIMIT )); then
    timestamp="$(date +"%d-%m-%Y %H:%M:%S")"
    echo "$timestamp INFO: $user has not logged in $DAYS_LIMIT days" >> "$LOG_FILE"
    rm -fr "$dir"
    timestamp="$(date +"%d-%m-%Y %H:%M:%S")"
    echo "$timestamp INFO: $user home directory has been cleared" >> "$LOG_FILE"
  fi
done'

CRON_TEMPLATE='
# custom scripts
@reboot root /home/secsuperuser/scripts/clearaccount.sh "student@SEC.local"
@reboot root /home/secsuperuser/scripts/clearaccounts.sh
@reboot apt update && apt upgrade -y && apt autoremove -y
@reboot /bin/bash -c '\''for user in /home/*; do /bin/rm -rf "$user/.config/google-chrome/Singleton*"; done'\''
15 16 * * * root shutdown -h now'

mkdir /home/secsuperuser/scripts
echo "$CLEARACCOUNT_SCRIPT" > /home/secsuperuser/scripts/clearaccount.sh
echo "$CLEARACCOUNTS_SCRIPT" > /home/secsuperuser/scripts/clearaccount.sh
echo "$CRON_TEMPLATE" > /etc/crontab

# initialise customised ui
CONFIG='[org/gnome/settings-daemon/plugins/power]
ambient-enabled=false
idle-brightness=30
idle-dim=false
lid-close-ac-action="suspend"
lid-close-battery-action="suspend"
lid-close-suspend-with-external-monitor=true
power-button-action="interactive"
power-saver-profile-on-low-battery=false
sleep-inactive-ac-timeout=0
sleep-inactive-ac-type="nothing"
sleep-inactive-battery-timeout=0
sleep-inactive-battery-type="nothing"

[org/gnome/desktop/screensaver]
idle-activation-enabled=false
lock-delay=0
lock-enabled=false

[org/gnome/desktop/session]
idle-delay=0

[org/gnome/desktop/interface]
accent-color="purple"
color-scheme="prefer-dark"
clock-show-seconds=false
clock-show-weekday=true
show-battery-percentage=true

[org/gnome/desktop/input-sources]
sources=[("xkb", "gb")]

[org/gnome/shell/extensions/dash-to-dock]
autohide=false
dock-fixed=true
extend-height=true
dash-max-icon-size=54
dock-position="BOTTOM"

[org/gnome/shell/extensions/ding]
show-home=false'

LOCK='# [org/gnome/settings-daemon/plugins/power]
/org/gnome/settings-daemon/plugins/power/ambient-enabled
/org/gnome/settings-daemon/plugins/power/idle-brightness
/org/gnome/settings-daemon/plugins/power/idle-dim
/org/gnome/settings-daemon/plugins/power/lid-close-ac-action
/org/gnome/settings-daemon/plugins/power/lid-close-battery-action
/org/gnome/settings-daemon/plugins/power/lid-close-suspend-with-external-monitor
/org/gnome/settings-daemon/plugins/power/power-button-action
/org/gnome/settings-daemon/plugins/power/power-saver-profile-on-low-battery
/org/gnome/settings-daemon/plugins/power/sleep-inactive-ac-timeout
/org/gnome/settings-daemon/plugins/power/sleep-inactive-ac-type
/org/gnome/settings-daemon/plugins/power/sleep-inactive-battery-timeout
/org/gnome/settings-daemon/plugins/power/sleep-inactive-battery-type

# [org/gnome/desktop/screensaver]
/org/gnome/desktop/screensaver/idle-activation-enabled
/org/gnome/desktop/screensaver/lock-delay
/org/gnome/desktop/screensaver/lock-enabled

# [org/gnome/desktop/session]
/org/gnome/desktop/session/idle-delay

# [org/gnome/desktop/interface]
/org/gnome/desktop/interface/clock-show-weekday
/org/gnome/desktop/interface/show-battery-percentage

# [org/gnome/desktop/input-sources]
/org/gnome/desktop/input-sources/sources

# [org/gnome/shell/extensions/dash-to-dock]
#/org/gnome/shell/extensions/dash-to-dock/autohide
#/org/gnome/shell/extensions/dash-to-dock/dock-fixed
#/org/gnome/shell/extensions/dash-to-dock/extend-height
#/org/gnome/shell/extensions/dash-to-dock/dash-max-icon-size
#/org/gnome/shell/extensions/dash-to-dock/dock-position

[org/gnome/shell]
favorite-apps=["google-chrome.desktop", "firefox_firefox.desktop", "libreoffice-writer.desktop", "libreoffice-calc.desktop", "org.gnome.Nautilus.desktop", "org.gnome.Terminal.desktop", "code_code.desktop", "org.thonny.Thonny.desktop"]

# [org/gnome/shell/extensions/ding]
/org/gnome/shell/extensions/ding/show-home'

PROFILE_FILE="/etc/dconf/profile/custom"
mkdir -p /etc/dconf/profile
echo "user-db:user" > "$PROFILE_FILE"
echo "system-db:custom" >> "$PROFILE_FILE"

DB_FILE="/etc/dconf/db/custom.d/00-config"
DB_LOCK_FILE="/etc/dconf/db/custom.d/locks/00-lock"
sudo mkdir -p /etc/dconf/db/custom.d/locks
echo "$CONFIG" > "$DB_FILE"
echo "$LOCK" > "$DB_LOCK_FILE"

# hide apps from start menu
APPS=("x11vnc.desktop" "xtigervncviewer.desktop" "debian-xterm.desktop" "debian-uxterm.desktop")
for app in "${APPS[@]}"
do
    echo "NoDisplay=true" >> "/usr/share/applications/$app"
done

# delete all chrome shortcuts
find /home -type f -iname "chrome-*-Default.desktop" -delete

# microbit serial access
RULES_FILE="/etc/udev/rules.d/99-microbit.rules"
VENDOR_ID="0d28"
PRODUCT_ID="0204"

if ! [ -f "$RULES_FILE" ]; then
  echo "SUBSYSTEM==\"tty\", ATTRS{idVendor}==\"$VENDOR_ID\", ATTRS{idProduct}==\"$PRODUCT_ID\", MODE=\"0666\"" > "$RULES_FILE"
fi

udevadm control --reload

# final cleanup
apt autoremove -y

# reboot
reboot
