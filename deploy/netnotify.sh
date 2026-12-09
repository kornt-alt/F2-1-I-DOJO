#!/usr/bin/env bash
# แจ้ง Google Chat ว่า Pi ตัวนี้ได้ IP อะไร — เครื่องไม่มีจอ และรับ IP จาก DHCP (เปลี่ยนได้)
#   🟢 เปิดเครื่อง (หรือ service เริ่มใหม่) · 🟡 เน็ตหลุดแล้วกลับมา (บอกว่าหลุดนานเท่าไร) · 🔵 IP เปลี่ยน
# ตอนเน็ตหลุดส่งไม่ได้อยู่แล้ว — จดเวลาไว้ แล้วส่งตอนกลับมา · ส่งไม่ผ่านจะเก็บไว้ส่งรอบถัดไป
# ติดตั้ง: deploy/setup-netnotify.sh · webhook อยู่ใน /etc/f2_1_idojo/notify.env (ห้าม commit)
set -u

ENV_FILE=${NOTIFY_ENV:-/etc/f2_1_idojo/notify.env}
# shellcheck disable=SC1090
. "$ENV_FILE" || { echo "อ่าน $ENV_FILE ไม่ได้"; exit 1; }
: "${WEBHOOK_URL:?ต้องตั้ง WEBHOOK_URL ใน $ENV_FILE}"
IFACE=${IFACE:-wlan0}
NAME=${NAME:-F2-1 I-DOJO}
INTERVAL=${INTERVAL:-15}    # วินาทีต่อรอบตรวจ
DOWN_AFTER=${DOWN_AFTER:-2} # ตรวจไม่ผ่านติดกันกี่รอบถึงนับว่าหลุด (กันแจ้งตอนสัญญาณกระตุกแป๊บเดียว)

QUEUE=()
STATE=start
FAILS=0
LAST_IP=""
DOWN_SINCE=""
DOWN_EPOCH=0

ip_of() { ip -4 -o addr show dev "$IFACE" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1; }
ssid() {
  local s
  s=$(iw dev "$IFACE" link 2>/dev/null | awk -F': ' '/SSID/ {print $2; exit}')
  [ -n "$s" ] || s=$(wpa_cli -i "$IFACE" status 2>/dev/null | awk -F= '/^ssid=/ {print $2; exit}')
  printf '%s' "$s"
}
online() {
  local gw
  gw=$(ip route show default dev "$IFACE" 2>/dev/null | awk '{print $3; exit}')
  [ -n "$gw" ] || return 1
  ping -c1 -W2 "$gw" >/dev/null 2>&1 || curl -fsS -m 5 -o /dev/null https://chat.googleapis.com/ 2>/dev/null || return 1
}
duration() {
  local s=$1
  if [ "$s" -ge 3600 ]; then printf '%d ชม. %d นาที' $((s / 3600)) $((s % 3600 / 60))
  elif [ "$s" -ge 60 ]; then printf '%d นาที %d วินาที' $((s / 60)) $((s % 60))
  else printf '%d วินาที' "$s"; fi
}
info() {
  local ip=$1 net
  net=$(ssid)
  printf 'IP: *%s*%s\nหน้าเว็บ: http://%s/I-DOJO/gpio\nยิงสัญญาณ: http://%s/gpio?status=high&pulse=500' \
    "$ip" "${net:+ (WiFi $net)}" "$ip" "$ip"
}

send() {
  python3 -c 'import json,sys; print(json.dumps({"text": sys.argv[1]}))' "$1" |
    curl -fsS -m 15 -H 'Content-Type: application/json; charset=UTF-8' --data-binary @- "$WEBHOOK_URL" >/dev/null
}
flush() {
  while [ ${#QUEUE[@]} -gt 0 ]; do
    send "${QUEUE[0]}" || { echo "ส่งไม่ผ่าน ค้างไว้ ${#QUEUE[@]} ข้อความ"; return 1; }
    echo "ส่งแล้ว: ${QUEUE[0]%%$'\n'*}"
    QUEUE=("${QUEUE[@]:1}")
  done
}

echo "เริ่มตรวจ $IFACE ทุก ${INTERVAL}s"
while :; do
  ip=$(ip_of)
  if [ -n "$ip" ] && online; then
    FAILS=0
    if [ "$STATE" = start ]; then
      up=$(( $(cut -d. -f1 /proc/uptime) ))
      if [ "$up" -lt 600 ]; then head="🟢 *$NAME* เปิดเครื่องแล้ว (บูต $(uptime -s))"
      else head="🟢 *$NAME* ตัวแจ้งเตือนเริ่มใหม่ (เครื่องเปิดมา $(duration "$up"))"; fi
      QUEUE+=("$head"$'\n'"$(info "$ip")")
    elif [ "$STATE" = down ]; then
      QUEUE+=("🟡 *$NAME* สัญญาณกลับมาแล้ว — หลุดตั้งแต่ $DOWN_SINCE นาน $(duration $(( $(date +%s) - DOWN_EPOCH )))${LAST_IP:+ (IP เดิม $LAST_IP)}"$'\n'"$(info "$ip")")
    elif [ "$ip" != "$LAST_IP" ]; then
      QUEUE+=("🔵 *$NAME* IP เปลี่ยน $LAST_IP → $ip"$'\n'"$(info "$ip")")
    fi
    STATE=up
    LAST_IP=$ip
    flush || true
  else
    FAILS=$((FAILS + 1))
    if [ "$STATE" = up ] && [ "$FAILS" -ge "$DOWN_AFTER" ]; then
      STATE=down
      DOWN_EPOCH=$(( $(date +%s) - INTERVAL * (FAILS - 1) )) # นับจากรอบแรกที่ตรวจไม่ผ่าน
      DOWN_SINCE=$(date -d "@$DOWN_EPOCH" '+%Y-%m-%d %H:%M:%S')
      echo "เน็ตหลุด $DOWN_SINCE"
    fi
  fi
  sleep "$INTERVAL"
done
