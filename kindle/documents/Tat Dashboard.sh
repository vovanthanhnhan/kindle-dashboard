#!/bin/sh
# Name: Tat Dashboard

# Bấm vào "sách" này để TẮT dashboard: màn hình chờ của Kindle trở lại như cũ.
DIR=/mnt/us/dashboard
pkill -f "$DIR/loop.sh"
pkill -f "lipc-wait-event.*com.lab126.powerd goingToScreenSaver,outOfScreenSaver"
rm -f /tmp/dashboard_asleep
[ -f /tmp/dashboard_wifi_off ] && rm -f /tmp/dashboard_wifi_off && lipc-set-prop com.lab126.cmd wirelessEnable 1
echo "$(date '+%Y-%m-%d %H:%M:%S') === Tắt dashboard ===" >> "$DIR/log.txt"
eips 1 1 "Da tat dashboard"
exit 0
