require('dotenv').config();
const express = require('express');
const cors = require('cors');
const path = require('path');
const fs = require('fs');
const { setupGpio, createGpioRouter, GpioError, normalizeConfig } = require('./gpio');
const store = require('./configStore');

const app = express();

// ========== MIDDLEWARE ==========
// เปิดตรง port 5000 (ไม่มี Apache) frontend จะเรียก /I-DOJO/api/... — ตัด /I-DOJO ออกแบบเดียวกับ Apache/vite proxy
app.use((req, res, next) => {
  if (req.url.startsWith('/I-DOJO/api/')) req.url = req.url.slice('/I-DOJO'.length);
  next();
});
app.use(cors());
app.use(express.json({ limit: '1mb' }));

// ========== STATIC FILE SERVING + SPA FALLBACK ==========
// ใช้ตอนรันโดยไม่มี Apache (เปิดตรง port 5000) — บน Pi ส่วนนี้ Apache เสิร์ฟจาก backend/build เอง
const BUILD_PATH = path.join(__dirname, 'build');
if (fs.existsSync(BUILD_PATH)) {
  app.get('/', (req, res) => res.redirect('/I-DOJO/'));
  app.use('/I-DOJO', express.static(BUILD_PATH));
  app.get(['/I-DOJO', '/I-DOJO/*'], (req, res) => {
    res.sendFile(path.join(BUILD_PATH, 'index.html'));
  });
}

// ========== API ==========
const ready = setupGpio();

app.get('/api/health', (req, res) => {
  res.json({ ok: true, config: store.FILE });
});

// ---------- รับสัญญาณจากเครื่องอื่น: GET /gpio?status=high|low[&pulse=ms][&pin=n] ----------
//   /gpio?status=high            → ขา trigger HIGH ค้าง
//   /gpio?status=low             → ขา trigger LOW ค้าง
//   /gpio?status=high&pulse=500  → HIGH 500 ms แล้วคืนค่าเดิม (ตอบทันที ไม่รอ pulse จบ)
//   pin= ไม่ใส่ = ขา trigger ที่ตั้งไว้ในหน้า GPIO (ค่าเริ่มต้น GPIO17 / ขา 11)
// ยอมให้คั่นด้วย ? แทน & ได้ (/gpio?status=high?pulse=500) เพราะเครื่องที่ยิงมาอาจต่อ URL แบบนั้น
function parseLooseQuery(url) {
  const i = url.indexOf('?');
  const out = {};
  if (i < 0) return out;
  for (const part of url.slice(i + 1).split(/[?&]/)) {
    if (!part) continue;
    const [k, v = ''] = part.split('=');
    try {
      out[decodeURIComponent(k).trim().toLowerCase()] = decodeURIComponent(v).trim().toLowerCase();
    } catch {
      out[k.toLowerCase()] = v.toLowerCase();
    }
  }
  return out;
}

app.get(['/gpio', '/api/signal'], async (req, res) => {
  try {
    const ctl = await ready;
    if (!ctl) throw new GpioError('เปิด GPIO ไม่ได้ — ดู log ของ backend', 503);
    const q = parseLooseQuery(req.originalUrl);
    const status = { high: true, '1': true, on: true, low: false, '0': false, off: false }[q.status];
    if (status === undefined) throw new GpioError('ต้องใส่ status=high หรือ status=low เช่น /gpio?status=high&pulse=500');
    const cfg = normalizeConfig(await store.load());
    const pin = q.pin ? ctl.check(q.pin) : cfg.inspect.triggerPin;
    if (q.pulse !== undefined && q.pulse !== '') {
      const ms = Number(q.pulse);
      if (!Number.isFinite(ms) || ms < 1 || ms > 60_000) throw new GpioError('pulse ต้องเป็นตัวเลข 1–60000 (ms)');
      ctl.cancel(pin); // สัญญาณใหม่มาแทนรอบเดิมที่ยังไม่จบ
      ctl.pulse(pin, { ms, active: status ? 'high' : 'low' });
      return res.json({ ok: true, pin, status: status ? 'high' : 'low', pulse: Math.round(ms) });
    }
    await ctl.setLevel(pin, status);
    res.json({ ok: true, pin, status: status ? 'high' : 'low' });
  } catch (e) {
    if (!(e instanceof GpioError)) console.error('[signal]', e);
    res.status(e.status || 500).json({ ok: false, error: e.message || 'gpio error' });
  }
});

// pulse ขา trigger ตามค่าที่ตั้งไว้ในหน้า GPIO ทั้งหมด (เหมือนกดปุ่ม "สั่ง trigger") · ตอบหลัง pulse จบ
app.post('/api/trigger', async (req, res) => {
  try {
    const ctl = await ready;
    if (!ctl) throw new GpioError('เปิด GPIO ไม่ได้ — ดู log ของ backend', 503);
    const cfg = normalizeConfig(await store.load());
    res.json(await ctl.inspect(cfg.inspect));
  } catch (e) {
    if (!(e instanceof GpioError)) console.error('[trigger]', e);
    res.status(e.status || 500).json({ error: e.message || 'trigger error' });
  }
});

// สั่งขาผ่าน raspi-gpio · เครื่องที่ไม่มี raspi-gpio หรือ GPIO_MOCK=1 = ขาจำลอง · ปิดโปรแกรมแล้วคืนค่าขาเดิม
app.use('/api/gpio', createGpioRouter({ store, ready }));

// ========== START ==========
const PORT = process.env.PORT || 5000;
app.listen(PORT, () => {
  console.log(`F2-1 I-DOJO GPIO trigger server running on port ${PORT} (config: ${store.FILE})`);
});
