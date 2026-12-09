# F2-1-I-DOJO — GPIO trigger

Raspberry Pi ที่มีหน้าที่เดียว: **รับสัญญาณผ่าน HTTP แล้วสั่งขา GPIO** · ไม่มี DB (config เป็นไฟล์ JSON)
แยกมาจาก `D:\SCRIPT\IOT\F1-I-DOJO` (ซึ่งแยกมาจาก F4) — มีหน้า GPIO ไว้ดู/ทดสอบขาเหมือน F1

## ยิงสัญญาณ

```
GET http://192.168.1.41/gpio?status=high              ขา trigger HIGH ค้าง
GET http://192.168.1.41/gpio?status=low               ขา trigger LOW ค้าง
GET http://192.168.1.41/gpio?status=high&pulse=500    HIGH 500 ms แล้วคืนค่าเดิม (ตอบทันที)
GET http://192.168.1.41/gpio?status=low&pulse=200&pin=27   ระบุขาเอง (BCM 2–27)
```
- ไม่ใส่ `pin` = ขา trigger ที่ตั้งไว้ในหน้า GPIO (ค่าเริ่มต้น GPIO17 / ขา physical 11)
- `pulse` หน่วย ms (1–60000) · คั่นด้วย `?` แทน `&` ก็ได้ (`/gpio?status=high?pulse=500`)
- ตอบ JSON `{"ok":true,"pin":17,"status":"high","pulse":500}` · ผิดรูป → 400 `{"ok":false,"error":"..."}`

หน้าเว็บดู/ทดสอบขา: `http://192.168.1.41/I-DOJO/gpio` — การ์ด "ยิงสัญญาณสั่งขา" เลือกขา/status/pulse แล้วได้ URL ไปใช้ได้เลย

## Dev บน Windows

ดับเบิลคลิก `run-dev.bat` → `http://localhost:5173/I-DOJO/` · ยิงทดสอบ `http://localhost:5000/gpio?status=high&pulse=500`
เครื่องที่ไม่มี `raspi-gpio` ใช้ขาจำลองอัตโนมัติ

Production บน Pi ดู `DEPLOYMENT.md`
