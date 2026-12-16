#!/bin/sh
# Name: Tat Dashboard
# Bấm vào "sách" này để TẮT dashboard: màn hình chờ của Kindle trở lại như cũ.
if [ -f /mnt/us/dashboard/ctl.sh ]; then
  sh /mnt/us/dashboard/ctl.sh stop
else
  eips 1 1 "Thieu dashboard/ctl.sh - chep lai thu muc dashboard"
fi
