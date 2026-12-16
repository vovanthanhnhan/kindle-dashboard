#!/bin/sh
# Name: Dashboard Lich & Todo

# Bấm vào "sách" này trong Thư viện: bật dashboard (nếu chưa bật) và cho Kindle ngủ để hiện dashboard ngay.
# Sau đó: bấm nút nguồn → về Kindle; bấm lần nữa → hiện dashboard.
# Tắt hẳn: bấm "Tat Dashboard" trong Thư viện.

DIR=/mnt/us/dashboard

if [ ! -f "$DIR/loop.sh" ] || [ ! -f "$DIR/config.sh" ]; then
  eips 1 1 "Thieu thu muc dashboard (loop.sh, config.sh)"
  exit 1
fi

. "$DIR/config.sh"
case "$IMAGE_URL" in
  *USERNAME*|*SECRET_PATH*|"")
    eips 1 1 "Chua sua IMAGE_URL trong dashboard/config.sh"
    exit 1 ;;
esac

if ! pgrep -f "$DIR/loop.sh" >/dev/null 2>&1; then
  # chạy nền, tách khỏi tiến trình giao diện để không bị dừng theo
  if command -v setsid >/dev/null 2>&1; then
    setsid sh "$DIR/loop.sh" >/dev/null 2>&1 < /dev/null &
  else
    nohup sh "$DIR/loop.sh" >/dev/null 2>&1 < /dev/null &
  fi
fi

eips 1 1 "Dang mo dashboard..."
sleep 3   # chờ loop.sh bắt đầu nghe sự kiện của powerd
lipc-set-prop com.lab126.powerd powerButton 1   # như bấm nút nguồn: Kindle ngủ → dashboard hiện lên
exit 0
