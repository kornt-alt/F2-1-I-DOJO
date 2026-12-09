// เก็บ config หน้า GPIO (ชื่อขา + ขา trigger) เป็นไฟล์ JSON แทนตาราง gpio_config — เครื่องนี้ไม่มี DB
// ไฟล์: backend/data/gpio_config.json (ไม่ commit) · ตั้งที่อื่นได้ด้วย CONFIG_FILE
// เขียนลงไฟล์ชั่วคราวก่อนแล้ว rename ทับ → ไฟดับกลางคันไฟล์ไม่พังครึ่ง ๆ

const fs = require('fs/promises');
const path = require('path');

const FILE = process.env.CONFIG_FILE
  ? path.resolve(process.env.CONFIG_FILE)
  : path.join(__dirname, 'data', 'gpio_config.json');

async function load() {
  try {
    return JSON.parse(await fs.readFile(FILE, 'utf8'));
  } catch (e) {
    if (e.code === 'ENOENT') return null; // ยังไม่เคยบันทึก = ใช้ค่าเริ่มต้น
    console.error(`[config] อ่าน ${FILE} ไม่ได้ ใช้ค่าเริ่มต้นแทน: ${e.message}`);
    return null;
  }
}

let writing = Promise.resolve();
function save(cfg) {
  // ต่อคิวกันสองคำขอเขียนทับกันกลางทาง
  writing = writing.catch(() => {}).then(async () => {
    await fs.mkdir(path.dirname(FILE), { recursive: true });
    const tmp = `${FILE}.tmp`;
    await fs.writeFile(tmp, JSON.stringify(cfg, null, 2));
    await fs.rename(tmp, FILE);
  });
  return writing;
}

module.exports = { load, save, FILE };
