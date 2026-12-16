#!/bin/sh
# Name: Dashboard Lich & Todo
# Bấm vào "sách" này: bật dashboard và cho Kindle ngủ để hiện dashboard ngay.
# Sau đó: bấm nút nguồn → về Kindle; bấm lần nữa (hoặc để Kindle tự ngủ) → hiện dashboard.
# Tắt hẳn: bấm "Tat Dashboard".
if [ -f /mnt/us/dashboard/ctl.sh ]; then
  sh /mnt/us/dashboard/ctl.sh start
else
  eips 1 1 "Thieu dashboard/ctl.sh - chep lai thu muc dashboard"
fi
