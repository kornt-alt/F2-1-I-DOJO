# F2-1-I-DOJO — Deployment

**ทุกการแก้โค้ดต้องไม่ทำให้ค่าในเอกสารนี้พัง** ถ้าต้องเปลี่ยน ให้แก้เอกสารนี้ใน commit เดียวกัน

## Production host

| รายการ | ค่า |
|---|---|
| เครื่อง | Raspberry Pi 4 Model B Rev 1.5 `192.168.1.41` (`raspberrypi`, aarch64, Raspberry Pi OS Bullseye) · WiFi `wlan0` วง `192.168.1.0/21` · **ยังไม่ได้ fix IP** (ถ้าเป็น DHCP อาจเปลี่ยนหลัง reboot) |
| Repo | `/var/www/f2_1_idojo` (git clone ของ `kornt-alt/F2-1-I-DOJO`, owner `pi`) |
| Web server | Apache2 :80 · vhost `000-default` + conf snippet `/etc/apache2/conf-available/f2_1_idojo.conf` (`a2enconf`) |
| Database | **ไม่มี** — config อยู่ที่ `backend/data/gpio_config.json` (สร้างเองตอนกดบันทึกในหน้า GPIO, ไม่ commit) |
| Node.js | v22.23.5 (NodeSource `/usr/bin/node`) · PM2 (`npm i -g`) |
| Process manager | PM2 process `f2_1_idojo` · รันเป็น user `pi` (อยู่กลุ่ม `gpio`, ห้าม root) · systemd unit `pm2-pi` (enabled, `pm2 resurrect` ตอนบูต) |

SSH: `ssh pi@192.168.1.41` (key auth, sudo ไม่ต้องใส่รหัส) · ติดตั้งครั้งแรก 2026-12-09 · apt: `bullseye-security` ย้ายไป `archive.debian.org` แล้ว (ไฟล์เดิม `/etc/apt/sources.list.bak-20261209`) — **อย่า `apt upgrade` ทั้งเครื่อง**

## URL

- **รับสัญญาณ** `http://192.168.1.41/gpio?status=high|low[&pulse=ms][&pin=n]` → Apache proxy → `http://127.0.0.1:5000/gpio`
- หน้าเว็บ `http://192.168.1.41/I-DOJO/gpio` · `/` เป็นหน้า default ของ Apache
- API `/I-DOJO/api/...` → Apache proxy → `http://127.0.0.1:5000/api/...`
- route: `GET /gpio`, `GET /api/signal` (= `/gpio`), `POST /api/trigger`, `GET /api/health`, `GET /api/gpio`, `POST /api/gpio/pin/:n/{high|low|input|pulse|release}`, `POST /api/gpio/release-all`, `POST /api/gpio/edges/clear`, `GET`/`PUT /api/gpio/config`, `POST /api/gpio/inspect`
- base path `/I-DOJO/` ตายตัว (`vite.config.ts` `base`, `routes.tsx` `basename`, Apache `Alias`)

## Config

`backend/.env` (ไม่ commit):
```
PORT=5000
# CONFIG_FILE=...   (ค่าเริ่มต้น backend/data/gpio_config.json)
```

## GPIO

- สั่งขาผ่านคำสั่ง `raspi-gpio` (มีใน Bullseye) — user ที่รัน PM2 ต้องอยู่กลุ่ม `gpio`
- `/gpio` ไม่ใส่ `pin` = ขา trigger ที่ตั้งในการ์ด "สั่ง trigger" ของหน้าเว็บ (ค่าเริ่มต้น GPIO17 / ขา 11)
- `status` ไม่มี `pulse` = ค้างระดับนั้นไว้จนมีคำสั่งใหม่ / กด "ปล่อย" / `pm2 restart` (คืนค่าเดิม)
- ไม่มี `raspi-gpio` (เช่น Bookworm ขึ้นไป) → **ตกไปใช้ขาจำลองเงียบ ๆ** — เช็ค `"driver":"raspi-gpio"` หลัง deploy เสมอ
- ไม่มีการตรวจสิทธิ์ — ใครถึง IP นี้ได้ก็สั่งขาได้

## ติดตั้งครั้งแรก (บน Pi)

```bash
sudo mkdir -p /var/www && sudo chown pi:pi /var/www && cd /var/www
git clone https://github.com/kornt-alt/F2-1-I-DOJO.git f2_1_idojo
cd f2_1_idojo/frontend && npm install && npm run build      # ต้องมี Node ก่อน
bash ../deploy/setup-pi.sh
```
`setup-pi.sh` แก้ apt ของ Bullseye, ลง apache2 + Node 22 + pm2, สร้าง `backend/.env`, ลง conf snippet Apache, `pm2 start` + `pm2 save` + `pm2 startup` · ต้องมี internet ตอนรัน

## แจ้ง IP ไป Google Chat (เครื่องไม่มีจอ + IP มาจาก DHCP)

systemd `f2_1-netnotify` (สคริปต์ `deploy/netnotify.sh` → `/usr/local/bin/f2_1-netnotify`, รันเป็น `pi`, enabled) ตรวจ `wlan0` ทุก 15 วินาที แล้วส่งข้อความเข้า Google Chat:
- 🟢 เปิดเครื่อง (ถ้า service เริ่มใหม่ตอนเครื่องเปิดมาเกิน 10 นาทีแล้ว จะขึ้นว่า "ตัวแจ้งเตือนเริ่มใหม่")
- 🟡 เน็ตหลุดแล้วกลับมา — ตอนหลุดส่งไม่ได้ จะบอกเวลาที่หลุดกับระยะเวลาตอนกลับมา (นับว่าหลุดเมื่อ ping gateway ไม่ผ่าน 2 รอบติดกัน)
- 🔵 IP เปลี่ยน
ทุกข้อความมี IP, WiFi, ลิงก์หน้าเว็บ และ URL ยิงสัญญาณ · ส่งไม่ผ่านจะเก็บไว้ส่งรอบถัดไป (หายถ้า service restart)

webhook URL อยู่ใน `/etc/f2_1_idojo/notify.env` (`root:pi` 640) **ห้าม commit** · ติดตั้ง/เปลี่ยน URL:
```bash
bash deploy/setup-netnotify.sh 'https://chat.googleapis.com/v1/spaces/.../messages?key=...&token=...'
bash deploy/setup-netnotify.sh          # อัปเดตสคริปต์อย่างเดียว ใช้ URL เดิม
journalctl -u f2_1-netnotify -n 20     # ดูว่าส่งอะไรไปบ้าง
```

## อัปเดตโค้ด

```bash
cd /var/www/f2_1_idojo && git pull
cd backend && npm install --omit=dev
cd ../frontend && npm install && npm run build
pm2 restart f2_1_idojo
```

## ตรวจหลัง deploy

```bash
curl -I http://localhost/I-DOJO/                         # 200
curl -s http://localhost/I-DOJO/api/health               # {"ok":true,...}
curl -s http://localhost/I-DOJO/api/gpio | head -c 40    # {"driver":"raspi-gpio",...
curl -s "http://localhost/gpio?status=high&pulse=200"    # {"ok":true,"pin":17,...}
pm2 logs f2_1_idojo --lines 20
```
