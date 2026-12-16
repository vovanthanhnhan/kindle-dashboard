#!/bin/sh
# Bật / tắt dashboard. Gọi từ 2 "sách" trong Thư viện:
#   sh /mnt/us/dashboard/ctl.sh start   (Dashboard Lich & Todo)
#   sh /mnt/us/dashboard/ctl.sh stop    (Tat Dashboard)
# Không dùng pkill/pgrep (firmware có thể không có): dò tiến trình thẳng trong /proc.
# Chạy BẢN SAO loop.sh ở /tmp để chép file mới vào Kindle qua USB không làm hỏng tiến trình đang chạy.

DIR="${DASH_DIR:-/mnt/us/dashboard}"
PROC="${DASH_PROC:-/proc}"
RUN="${DASH_RUN:-/tmp}/dashboard_loop.sh"
READY="${DASH_RUN:-/tmp}/dashboard_ready"
LOG="$DIR/log.txt"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') [ctl] $*" >> "$LOG"; }

# PID các tiến trình của dashboard: bản chạy loop.sh (cả kiểu cũ chạy thẳng dashboard/loop.sh)
# và lipc-wait-event nghe sự kiện của nó
pids() {
  for p in "$PROC"/[0-9]*; do
    [ -r "$p/cmdline" ] || continue
    c=$(tr '\000' ' ' < "$p/cmdline" 2>/dev/null)
    case "$c" in
      *dashboard_loop.sh*|*/dashboard/loop.sh*|*com.lab126.powerd*goingToScreenSaver,*) echo "${p##*/}" ;;
    esac
  done
}

stop_all() {
  list=$(pids)
  [ -n "$list" ] && kill $list 2>/dev/null
  sleep 1
  list=$(pids)
  [ -n "$list" ] && kill -9 $list 2>/dev/null
  rm -f "$READY" "${DASH_RUN:-/tmp}/dashboard_asleep"; rmdir "${DASH_RUN:-/tmp}/dashboard_lock" 2>/dev/null
  # dashboard đã tự tắt Wi-Fi thì bật lại
  if [ -f "${DASH_RUN:-/tmp}/dashboard_wifi_off" ]; then
    rm -f "${DASH_RUN:-/tmp}/dashboard_wifi_off"
    lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
  fi
}

case "$1" in
  stop)
    stop_all
    log "Đã tắt dashboard"
    eips 1 1 "Da tat dashboard                 "
    ;;
  start)
    log "Bấm mở dashboard"
    if [ ! -f "$DIR/loop.sh" ] || [ ! -f "$DIR/config.sh" ]; then
      eips 1 1 "Thieu loop.sh / config.sh trong thu muc dashboard"; exit 1
    fi
    . "$DIR/config.sh"
    case "$IMAGE_URL" in
      *USERNAME*|*SECRET_PATH*|"") eips 1 1 "Chua sua IMAGE_URL trong dashboard/config.sh"; exit 1 ;;
    esac
    stop_all   # luôn chạy lại từ đầu: không bao giờ kẹt với bản cũ
    cp "$DIR/loop.sh" "$RUN" || { log "Không chép được loop.sh sang /tmp"; eips 1 1 "Loi: khong chep duoc loop.sh"; exit 1; }
    # chạy nền, tách khỏi tiến trình giao diện; lỗi (nếu có) ghi vào log.txt
    if command -v setsid >/dev/null 2>&1; then
      setsid sh "$RUN" >> "$LOG" 2>&1 < /dev/null &
    else
      nohup sh "$RUN" >> "$LOG" 2>&1 < /dev/null &
    fi
    # chờ loop.sh báo đã sẵn sàng nghe sự kiện (tối đa 15 giây)
    i=0
    while [ ! -f "$READY" ] && [ $i -lt 15 ]; do sleep 1; i=$((i + 1)); done
    if [ -f "$READY" ]; then
      eips 1 1 "Dang mo dashboard...             "
      sleep 2
      lipc-set-prop com.lab126.powerd powerButton 1   # như bấm nút nguồn: Kindle ngủ → dashboard hiện lên
    else
      log "LỖI: loop.sh không khởi động được (xem các dòng phía trên)"
      eips 1 1 "Loi: dashboard khong chay. Xem dashboard/log.txt"
    fi
    ;;
  *)
    echo "Dùng: ctl.sh start|stop"; exit 1 ;;
esac
