#!/bin/sh
# Name: Dashboard Lich & Todo

# Bấm vào "sách" này trong thư viện để BẬT dashboard làm màn hình chờ.
# Bật rồi: bấm nút nguồn → hiện dashboard; bấm lần nữa → về Kindle.
# Bấm lại "sách" này lần nữa để TẮT dashboard (màn hình chờ trở lại như cũ).

DIR=/mnt/us/dashboard

if [ ! -f "$DIR/loop.sh" ] || [ ! -f "$DIR/config.sh" ]; then
  echo "Thieu thu muc /mnt/us/dashboard (loop.sh, config.sh)."
  echo "Chep thu muc 'dashboard' vao goc o Kindle roi thu lai."
  exit 1
fi

. "$DIR/config.sh"
case "$IMAGE_URL" in
  *USERNAME*|*SECRET_PATH*|"")
    echo "Chua sua IMAGE_URL trong dashboard/config.sh"
    exit 1 ;;
esac

if pgrep -f "$DIR/loop.sh" >/dev/null 2>&1; then
  pkill -f "$DIR/loop.sh"
  pkill -f "lipc-wait-event -m com.lab126.powerd goingToScreenSaver"
  echo "$(date '+%Y-%m-%d %H:%M:%S') === Tắt dashboard ===" >> "$DIR/log.txt"
  echo "Da TAT dashboard."
  echo "Bam lai 'Dashboard Lich & Todo' de bat lai."
  exit 0
fi

echo "Da BAT dashboard."
echo "Bam nut nguon: hien dashboard."
echo "Bam nut nguon lan nua: ve Kindle."
# chạy nền, tách khỏi tiến trình giao diện để không bị dừng theo
if command -v setsid >/dev/null 2>&1; then
  setsid sh "$DIR/loop.sh" >/dev/null 2>&1 < /dev/null &
else
  nohup sh "$DIR/loop.sh" >/dev/null 2>&1 < /dev/null &
fi
exit 0
