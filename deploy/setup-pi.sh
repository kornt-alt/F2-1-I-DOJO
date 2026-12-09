#!/usr/bin/env bash
# ติดตั้งครั้งแรกบน Pi (Raspberry Pi OS Bullseye): Apache + Node 22 + PM2 แล้วรัน backend — ไม่มี DB (config เป็นไฟล์ JSON)
# ใช้: git clone repo ไปที่ /var/www/f2_1_idojo แล้ว build frontend (cd frontend && npm install && npm run build) ก่อน แล้วรัน
#   bash deploy/setup-pi.sh     (รันในชื่อ user ที่จะรัน PM2 — ต้องอยู่กลุ่ม gpio และ sudo ได้ · ห้ามรันเป็น root)
# รันซ้ำได้: ข้ามส่วนที่ทำไปแล้ว · ไม่เขียนทับ backend/.env ที่มีอยู่
set -euo pipefail

APP_DIR=/var/www/f2_1_idojo
APP_NAME=f2_1_idojo
RUN_USER=$(id -un)
HERE=$(cd "$(dirname "$0")" && pwd)

[ "$RUN_USER" = root ] && { echo "ห้ามรันเป็น root — รันในชื่อ user ที่จะรัน PM2"; exit 1; }
id -nG | grep -qw gpio || { echo "user $RUN_USER ไม่อยู่กลุ่ม gpio: sudo usermod -aG gpio $RUN_USER แล้ว login ใหม่"; exit 1; }
[ -f "$APP_DIR/backend/index.js" ] || { echo "ไม่พบ $APP_DIR/backend/index.js — git clone ก่อน"; exit 1; }
[ -f "$APP_DIR/backend/build/index.html" ] || { echo "ไม่พบ backend/build — cd frontend && npm install && npm run build ก่อน"; exit 1; }
command -v raspi-gpio >/dev/null || echo "!! ไม่พบ raspi-gpio (OS ใหม่กว่า Bullseye?) — backend จะใช้ขาจำลอง สั่งขาจริงไม่ได้"

echo "== 1. apt: apache2"
# Bullseye หมด LTS แล้ว: ไฟล์ .deb ของ bullseye-security ย้ายไป archive.debian.org (security.debian.org ได้ 404)
if grep -q "^deb http://security.debian.org/debian-security bullseye-security" /etc/apt/sources.list; then
  sudo cp -n /etc/apt/sources.list /etc/apt/sources.list.bak
  sudo sed -i "s#^deb http://security.debian.org/debian-security bullseye-security#deb http://archive.debian.org/debian-security bullseye-security#" /etc/apt/sources.list
fi
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y apache2 curl ca-certificates

echo "== 2. Node.js 22 LTS (NodeSource) + PM2"
if ! command -v node >/dev/null || [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 18 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt-get install -y nodejs
fi
command -v pm2 >/dev/null || sudo npm install -g pm2
node -v; pm2 -v

echo "== 3. backend/.env + npm install"
ENV_FILE="$APP_DIR/backend/.env"
if [ ! -f "$ENV_FILE" ]; then
  printf 'PORT=5000\n' > "$ENV_FILE"
  echo "สร้าง $ENV_FILE แล้ว"
else
  echo "มี $ENV_FILE อยู่แล้ว — ไม่แตะ"
fi
mkdir -p "$APP_DIR/backend/data"
(cd "$APP_DIR/backend" && npm install --omit=dev --no-audit --no-fund)

echo "== 4. Apache (conf snippet ใช้กับ 000-default → http://localhost/I-DOJO/ + /gpio)"
sudo cp "$HERE/apache-f2_1_idojo.conf" /etc/apache2/conf-available/f2_1_idojo.conf
sudo a2enmod rewrite proxy proxy_http alias >/dev/null
sudo a2enconf f2_1_idojo >/dev/null
sudo apache2ctl configtest
sudo systemctl enable apache2
sudo systemctl reload apache2

echo "== 5. PM2 ($APP_NAME) + startup ตอนบูต"
cd "$APP_DIR/backend"
if pm2 describe "$APP_NAME" >/dev/null 2>&1; then pm2 restart "$APP_NAME"; else pm2 start index.js --name "$APP_NAME"; fi
pm2 save
sudo env PATH="$PATH" "$(command -v pm2)" startup systemd -u "$RUN_USER" --hp "$HOME"
pm2 save

echo "== 6. ตรวจ"
sleep 3
curl -s -o /dev/null -w "frontend /I-DOJO/ -> %{http_code}\n" http://localhost/I-DOJO/
curl -s http://localhost/I-DOJO/api/health; echo
curl -s http://localhost/I-DOJO/api/gpio | head -c 40; echo
curl -s "http://localhost/gpio?status=x"; echo   # ต้องได้ error 400 "ต้องใส่ status=..." (ยังไม่สั่งขา)
echo "เสร็จ: หน้าเว็บ http://$(hostname -I | awk '{print $1}')/I-DOJO/gpio · ยิงสัญญาณ http://$(hostname -I | awk '{print $1}')/gpio?status=high&pulse=500"
