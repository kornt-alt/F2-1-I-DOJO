# Changelog

## [Unreleased]

### Added — เริ่มโปรเจกต์ F2-1-I-DOJO (Pi รับสัญญาณ → สั่งขา GPIO, IP 192.168.1.41)
- ก๊อปโครงจาก F1-I-DOJO (หน้า `/I-DOJO/gpio` + `backend/gpio.js`) เอาไว้ดู/ทดสอบขา
- `GET /gpio?status=high|low[&pulse=ms][&pin=n]` รับสัญญาณจากเครื่องอื่น: ไม่ใส่ `pulse` = ค้างระดับ, ใส่ `pulse` = pulse ตามเวลาแล้วคืนค่าเดิม, ไม่ใส่ `pin` = ขา trigger ที่ตั้งไว้ (ค่าเริ่มต้น GPIO17) · คั่นด้วย `?` แทน `&` ก็ได้ · alias `/api/signal`
- การ์ด "ยิงสัญญาณสั่งขา" ในหน้า GPIO: เลือกขา (GPIO + เลขขา physical + ชื่อขา) / HIGH-LOW / pulse หรือค้าง → ได้ URL `/gpio?...&pin=n` พร้อมปุ่มคัดลอก และปุ่มยิงทดสอบ (ต้องปลดล็อกสั่งขาก่อน) · ติ๊กไม่ใส่ `pin` ได้ถ้าจะให้ตามขา trigger ที่ตั้งไว้
- `POST /api/trigger` = กดปุ่ม "สั่ง trigger" จากภายนอก
- header / title เป็น F2-1

### Changed — ไม่มี MariaDB
- config หน้า GPIO (ชื่อขา + ขา trigger) เก็บที่ `backend/data/gpio_config.json` แทนตาราง `gpio_config` (`backend/configStore.js`, เขียนแบบ atomic) · เอา `mariadb`, PGlite และ `backend/db/` ออก
- `deploy/setup-pi.sh` ไม่ลง MariaDB · Apache conf `deploy/apache-f2_1_idojo.conf` เพิ่ม proxy `/gpio` · PM2 `f2_1_idojo` ที่ `/var/www/f2_1_idojo`
- `run-dev.bat` ไม่ถามเรื่อง DB แล้ว

### Added — แจ้ง IP ไป Google Chat
- Pi ไม่มีจอ และรับ IP จาก DHCP · systemd `f2_1-netnotify` (`deploy/netnotify.sh` + `deploy/f2_1-netnotify.service` + `deploy/setup-netnotify.sh`) ส่ง IP / WiFi / ลิงก์หน้าเว็บ เข้า Google Chat ตอนเปิดเครื่อง, ตอนเน็ตหลุดแล้วกลับมา (บอกว่าหลุดนานเท่าไร) และตอน IP เปลี่ยน · webhook เก็บที่ `/etc/f2_1_idojo/notify.env` บน Pi ไม่อยู่ใน repo
- ติดตั้งบน `192.168.1.41` แล้ว ส่งข้อความเปิดเครื่องครั้งแรกผ่าน

### Changed — deploy บน Pi `192.168.1.41` (2026-12-09)
- git clone `kornt-alt/F2-1-I-DOJO` ที่ `/var/www/f2_1_idojo` · ลง Node 22 + PM2 + Apache · PM2 `f2_1_idojo` + `pm2 startup` (unit `pm2-pi`) · ตรวจแล้ว `/I-DOJO/api/gpio` อ่านขาจริง (`raspi-gpio`) และ `/gpio?...` เรียกจาก LAN ได้
- แก้ apt ของ Pi: `bullseye-security` ย้ายไป `archive.debian.org`
- เอกสารแก้ชื่อ repo เป็น `F2-1-I-DOJO` (ขีด ไม่ใช่ underscore)
