#!/bin/sh
# Dashboard làm MÀN HÌNH CHỜ của Kindle:
#   bấm nút nguồn → Kindle ngủ, dashboard hiện lên; bấm lần nữa → về giao diện Kindle ngay.
#   Trong lúc ngủ, cứ INTERVAL_MIN phút Kindle tự thức dậy tải ảnh mới rồi ngủ tiếp.
# Không tắt giao diện, không tự ép máy ngủ: để powerd của Kindle lo ngủ/thức, ta chỉ
#   - vẽ ảnh khi powerd báo "goingToScreenSaver" / "wakeupFromSuspend"
#   - hẹn giờ thức bằng rtcWakeup khi powerd báo "readyToSuspend"
# (Cách cũ tự ép ngủ bằng /sys/power/state thì giành quyền với powerd: Wi-Fi không lên, nút nguồn vô tác dụng.)
# Được ctl.sh chạy nền (bản sao ở /tmp); bật/tắt bằng 2 "sách" Dashboard Lich & Todo / Tat Dashboard.

DIR="${DASH_DIR:-/mnt/us/dashboard}"
LOG="$DIR/log.txt"
IMG="$DIR/dashboard.png"   # giữ ảnh gần nhất để vẽ ngay khi Kindle đi ngủ
RUNDIR="${DASH_RUN:-/tmp}"
TMP="$RUNDIR/dashboard.png"
LOCK="$RUNDIR/dashboard_lock"
. "$DIR/config.sh"

log() {
  echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"
  if [ "$(wc -c < "$LOG")" -gt 200000 ]; then tail -n 300 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"; fi
}

battery() {
  b=$(lipc-get-prop com.lab126.powerd battLevel 2>/dev/null)
  [ -n "$b" ] || b=$(lipc-get-prop com.lab126.powerd status 2>/dev/null | grep "Battery Level:" | cut -d: -f2 | tr -d '% ')
  echo "${b:-100}"
}

FLAG="$RUNDIR/dashboard_asleep"   # có file = Kindle đang ở màn hình chờ (đặt/xoá theo sự kiện powerd)
asleep() { [ -f "$FLAG" ]; }

wait_net() {   # chờ tối đa 40 giây đến khi có Internet
  i=0
  while [ $i -lt 40 ]; do
    curl -s -m 5 -o /dev/null -I "$IMAGE_URL" && return 0
    sleep 1
    i=$((i + 1))
  done
  return 1
}

fetch() {
  # xin powerd hoãn ngủ một chút cho kịp tải (bỏ qua nếu firmware không có)
  lipc-set-prop -i com.lab126.powerd deferSuspend 60 2>/dev/null
  [ "$(lipc-get-prop com.lab126.cmd wirelessEnable 2>/dev/null)" = 1 ] || lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
  wait_net || { log "Không có mạng"; return 1; }
  rm -f "$TMP"
  curl -s -L -m 60 -o "$TMP" "$IMAGE_URL?t=$(date +%s)"   # ?t= để CDN không trả ảnh cũ
  [ -s "$TMP" ] || { log "Tải ảnh thất bại"; return 1; }
  cp "$TMP" "$IMG"   # cp chứ không mv: ổ FAT của Kindle không giữ được chủ sở hữu file
  return 0
}

show() {
  [ -s "$IMG" ] || return 1
  out=$(eips -f -g "$IMG" 2>&1) || log "eips lỗi: $out"
  b=$(battery)
  [ "$b" -lt "${LOW_BATTERY:-15}" ] 2>/dev/null && eips 1 1 "PIN YEU ${b}% - HAY SAC"
  log "Đã vẽ (pin ${b}%)"
}

WIFI_FLAG="$RUNDIR/dashboard_wifi_off"   # có file = dashboard đã tự tắt Wi-Fi (để bật lại khi bạn dùng Kindle)
refresh() {   # tải ảnh mới; nếu Kindle vẫn đang ngủ thì vẽ lên rồi tắt Wi-Fi tới lần tải sau
  mkdir "$LOCK" 2>/dev/null || return 0   # đang có lần tải khác chạy thì thôi
  fetch && asleep && show
  if asleep && [ "${WIFI_OFF_WHILE_SLEEP:-1}" = 1 ]; then
    lipc-set-prop com.lab126.cmd wirelessEnable 0 2>/dev/null && touch "$WIFI_FLAG"
  fi
  rmdir "$LOCK" 2>/dev/null
}

sleep_secs() {
  mins=${INTERVAL_MIN:-30}
  [ "$mins" -ge 5 ] 2>/dev/null || mins=5
  h=$(date +%H | sed 's/^0//'); h=${h:-0}
  ns=${NIGHT_START:-23}; ne=${NIGHT_END:-6}
  if [ "$ns" != "$ne" ]; then
    night=0
    if [ "$ns" -gt "$ne" ]; then { [ "$h" -ge "$ns" ] || [ "$h" -lt "$ne" ]; } && night=1
    else { [ "$h" -ge "$ns" ] && [ "$h" -lt "$ne" ]; } && night=1; fi
    if [ $night -eq 1 ]; then
      left=$(( (ne - h + 24) % 24 ))
      [ $left -eq 0 ] && left=24
      until_end=$(( left * 3600 - $(date +%M | sed 's/^0//;s/^$/0/') * 60 ))
      nim=${NIGHT_INTERVAL_MIN:-0}
      if [ "$nim" -ge 5 ] 2>/dev/null && [ $(( nim * 60 )) -lt $until_end ]; then
        echo $(( nim * 60 ))
      else
        echo $until_end
      fi
      return
    fi
  fi
  echo $(( mins * 60 ))
}

log "=== Bật dashboard (màn hình chờ) ==="
rm -f "$FLAG"; rmdir "$LOCK" 2>/dev/null

# Theo dõi sự kiện của powerd. Việc tải chạy nền (&) để không lỡ readyToSuspend
# (powerd có lúc chỉ báo trước 1–2 giây rồi ngủ luôn).
EVENTS=goingToScreenSaver,outOfScreenSaver,readyToSuspend,wakeupFromSuspend
events() {
  lipc-wait-event -m com.lab126.powerd $EVENTS 2>>"$LOG"
  # -m (nghe liên tục) không chạy được thì nghe từng sự kiện một
  log "lipc-wait-event -m dừng, chuyển sang nghe từng sự kiện"
  while true; do lipc-wait-event com.lab126.powerd $EVENTS 2>>"$LOG" || sleep 5; done
}

touch "$RUNDIR/dashboard_ready"   # báo cho ctl.sh: đã sẵn sàng, được cho Kindle ngủ
events | while read -r ev _; do
  case "$ev" in
    goingToScreenSaver)
      touch "$FLAG"
      # chạy nền để không chặn readyToSuspend; chờ Kindle vẽ màn hình chờ của nó xong rồi vẽ đè dashboard lên
      ( sleep 3; asleep && show; refresh ) & ;;
    outOfScreenSaver)
      rm -f "$FLAG"
      # bạn mở Kindle ra dùng: bật lại Wi-Fi nếu chính dashboard đã tắt nó
      if [ -f "$WIFI_FLAG" ]; then rm -f "$WIFI_FLAG"; lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null; fi ;;
    readyToSuspend)
      s=$(sleep_secs)
      lipc-set-prop -i com.lab126.powerd rtcWakeup "$s" 2>/dev/null
      log "Hẹn thức dậy sau ${s}s" ;;
    wakeupFromSuspend)
      asleep && refresh & ;;
  esac
done
