#!/bin/bash
# Mô phỏng dashboard trên Mac/Linux bằng lệnh giả thay cho lipc/eips của Kindle.
# Chạy:  bash kindle/sim_test.sh     → in PASS/FAIL từng bước. Không chép file này vào Kindle.
set -u
SRC="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'kill $(jobs -p) 2>/dev/null; pkill -f "$T/" 2>/dev/null; rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/dashboard" "$T/run" "$T/proc"
cp "$SRC/dashboard/loop.sh" "$SRC/dashboard/ctl.sh" "$T/dashboard/"
cat > "$T/dashboard/config.sh" <<'EOF'
IMAGE_URL="https://example.invalid/x/dashboard.png"
INTERVAL_MIN=15
NIGHT_START=0
NIGHT_END=0
NIGHT_INTERVAL_MIN=240
WIFI_OFF_WHILE_SLEEP=1
LOW_BATTERY=15
EOF
export SIMLOG="$T/calls.log" EVQ="$T/events"; : > "$SIMLOG"; : > "$EVQ"
# lipc-wait-event giả: đọc sự kiện từ file hàng đợi $EVQ (test ghi vào đó)
cat > "$T/bin/lipc-wait-event" <<'EOF'
#!/bin/bash
[ "$1" = "-m" ] || { sleep 1000; exit 0; }
tail -n 0 -f "$EVQ"
EOF
printf '#!/bin/sh\necho "SET $*" >> "$SIMLOG"\n' > "$T/bin/lipc-set-prop"
printf '#!/bin/sh\ncase "$2" in battLevel) echo 80;; wirelessEnable) cat "$SIMLOG.wifi" 2>/dev/null || echo 1;; esac\n' > "$T/bin/lipc-get-prop"
printf '#!/bin/sh\necho "EIPS $*" >> "$SIMLOG"\n' > "$T/bin/eips"
cat > "$T/bin/curl" <<'EOF'
#!/bin/sh
out=""; while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
[ -n "$out" ] && [ "$out" != /dev/null ] && { sleep 1; echo PNG > "$out"; }; exit 0
EOF
chmod +x "$T/bin/"*
export PATH="$T/bin:$PATH" DASH_DIR="$T/dashboard" DASH_RUN="$T/run" DASH_PROC="$T/proc"

# /proc giả dựng từ ps (macOS không có /proc)
# (chỉ lấy tiến trình của bài test, để không đụng tiến trình khác trên máy)
mkproc() { rm -rf "$T/proc"/*; ps -axo pid=,command= | grep -F "$T/" | while read -r pid cmd; do mkdir -p "$T/proc/$pid"; printf '%s' "$cmd" > "$T/proc/$pid/cmdline"; done; }
running() { ps -axo command= | grep "$T/run/dashboard_loop.sh" | grep -vc grep | tr -d ' '; }
ev() { echo "$1" >> "$EVQ"; sleep "${2:-1}"; }
fail=0; check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }

# 1. Bản cũ (kiểu trước) đang chạy thẳng dashboard/loop.sh → start phải dọn nó
(exec -a "sh $T/dashboard/loop.sh" sleep 1000) & legacy=$!
mkproc; sh "$T/dashboard/ctl.sh" start
check "start: dọn bản cũ" "! kill -0 $legacy 2>/dev/null"
check "start: loop chạy đúng 1 bản" "[ \$(running) -ge 1 ]"
check "start: báo sẵn sàng rồi mới cho Kindle ngủ" "grep -q 'powerButton 1' '$SIMLOG'"

# 2. Kindle ngủ → vẽ ảnh, tải, tắt Wi-Fi; readyToSuspend → hẹn giờ thức
ev goingToScreenSaver 6
check "ngủ: vẽ dashboard" "grep -q 'Đã vẽ' '$T/dashboard/log.txt'"
check "ngủ: tắt Wi-Fi sau khi tải" "grep -q 'wirelessEnable 0' '$SIMLOG'"
ev "readyToSuspend 2" 1
check "hẹn giờ thức 900s" "grep -q 'rtcWakeup 900' '$SIMLOG'"

# 3. Thức dậy theo giờ hẹn → tải + vẽ lại
n=$(grep -c 'Đã vẽ' "$T/dashboard/log.txt")
ev "wakeupFromSuspend 0" 4
check "thức theo hẹn: vẽ lại" "[ \$(grep -c 'Đã vẽ' '$T/dashboard/log.txt') -gt $n ]"

# 4. Bấm nút nguồn để đọc sách → bật lại Wi-Fi, lần thức sau KHÔNG vẽ đè
ev "outOfScreenSaver 1" 1
check "mở Kindle: bật lại Wi-Fi" "tail -3 '$SIMLOG' | grep -q 'wirelessEnable 1'"
n=$(grep -c 'Đã vẽ' "$T/dashboard/log.txt")
ev "wakeupFromSuspend 0" 3
check "đang đọc sách: không vẽ đè" "[ \$(grep -c 'Đã vẽ' '$T/dashboard/log.txt') -eq $n ]"

# 5. Chép đè loop.sh lúc đang chạy (như cắm USB chép file) → bản đang chạy không bị ảnh hưởng
echo 'echo HONG' > "$T/dashboard/loop.sh"
ev goingToScreenSaver 6
check "chép đè loop.sh: vẫn chạy bình thường" "[ \$(grep -c 'Đã vẽ' '$T/dashboard/log.txt') -gt $n ]"
cp "$SRC/dashboard/loop.sh" "$T/dashboard/loop.sh"

# 6. Bấm mở lần nữa → chạy lại sạch, chỉ còn 1 bản
mkproc; sh "$T/dashboard/ctl.sh" start; sleep 1
check "mở lại: chỉ 1 bản loop" "[ \$(running) -ge 1 ] && [ \$(grep -c '=== Bật dashboard' '$T/dashboard/log.txt') -eq 2 ]"

# 7. Tắt → không còn tiến trình nào, Wi-Fi được bật lại nếu đang tắt
ev goingToScreenSaver 6
mkproc; sh "$T/dashboard/ctl.sh" stop
check "tắt: hết tiến trình" "[ \$(running) -eq 0 ]"
check "tắt: Wi-Fi bật lại" "tail -3 '$SIMLOG' | grep -q 'wirelessEnable 1'"

echo; [ $fail = 0 ] && echo "TẤT CẢ PASS" || { echo "CÓ LỖI — log:"; cat "$T/dashboard/log.txt"; }
exit $fail
