#!/usr/bin/env bash
# ติดตั้งตัวแจ้ง IP ไป Google Chat (systemd f2_1-netnotify) · รันซ้ำได้ (อัปเดตสคริปต์ + restart)
#   bash deploy/setup-netnotify.sh 'https://chat.googleapis.com/v1/spaces/.../messages?key=...&token=...'
#   ไม่ใส่ URL = ใช้ค่าเดิมใน /etc/f2_1_idojo/notify.env
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ENV_FILE=/etc/f2_1_idojo/notify.env
RUN_USER=$(id -un)

sudo mkdir -p /etc/f2_1_idojo
if [ $# -ge 1 ]; then
  printf 'WEBHOOK_URL=%q\nIFACE=wlan0\n' "$1" | sudo tee "$ENV_FILE" >/dev/null
fi
[ -f "$ENV_FILE" ] || { echo "ยังไม่มี $ENV_FILE — ใส่ webhook URL เป็น argument"; exit 1; }
sudo chown "root:$RUN_USER" "$ENV_FILE"
sudo chmod 640 "$ENV_FILE"

sudo install -m 755 "$HERE/netnotify.sh" /usr/local/bin/f2_1-netnotify
sed "s/^User=.*/User=$RUN_USER/" "$HERE/f2_1-netnotify.service" | sudo tee /etc/systemd/system/f2_1-netnotify.service >/dev/null
sudo systemctl daemon-reload
sudo systemctl enable f2_1-netnotify >/dev/null
sudo systemctl restart f2_1-netnotify
sleep 5
systemctl --no-pager status f2_1-netnotify | head -5
journalctl -u f2_1-netnotify -n 5 --no-pager
