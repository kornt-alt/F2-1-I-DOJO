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
