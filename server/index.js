/**
 * 双色球数据服务
 * 提供：历史数据查询、统计、中奖核对 API，并定时更新开奖数据
 */
const express = require('express');
const cors = require('cors');
const fs = require('fs');
const path = require('path');
const schedule = require('node-schedule');
const { updateData } = require('./update');

const app = express();
app.use(cors());
app.use(express.json());

const DATA_FILE = path.join(__dirname, '..', 'data', 'ssq_history.json');
const PORT = process.env.PORT || 3000;

/** 读取历史数据 */
function loadData() {
  try {
    const raw = fs.readFileSync(DATA_FILE, 'utf-8');
    const json = JSON.parse(raw);
    return Array.isArray(json) ? json : (json.data || []);
  } catch (e) {
    console.error('读取数据文件失败:', e.message);
    return [];
  }
}

/** 中奖判定（与前端 core.js 逻辑一致） */
function checkPrize(userRed, userBlue, winRed, winBlue, prizegrades) {
  const redSet = new Set(winRed.map(Number));
  const hitRed = userRed.filter(n => redSet.has(Number(n))).length;
  const hitBlue = Number(userBlue) === Number(winBlue) ? 1 : 0;
  let level = 0, name = '未中奖', fixedMoney = 0;
  if (hitRed === 6 && hitBlue === 1) { level = 1; name = '一等奖'; }
  else if (hitRed === 6 && hitBlue === 0) { level = 2; name = '二等奖'; }
  else if (hitRed === 5 && hitBlue === 1) { level = 3; name = '三等奖'; fixedMoney = 3000; }
  else if ((hitRed === 5 && hitBlue === 0) || (hitRed === 4 && hitBlue === 1)) { level = 4; name = '四等奖'; fixedMoney = 200; }
  else if ((hitRed === 4 && hitBlue === 0) || (hitRed === 3 && hitBlue === 1)) { level = 5; name = '五等奖'; fixedMoney = 10; }
  else if (hitBlue === 1 && hitRed <= 2) { level = 6; name = '六等奖'; fixedMoney = 5; }
  let money = fixedMoney;
  if (prizegrades && (level === 1 || level === 2)) {
    const pg = prizegrades.find(p => Number(p.type) === level);
    if (pg && pg.money && /^\d+$/.test(String(pg.money).replace(/,/g, ''))) {
      money = parseInt(String(pg.money).replace(/,/g, ''), 10);
    }
  }
  return { level, name, money, isPrize: level > 0, hitRed, hitBlue };
}

// ===== API 路由 =====

/** 获取全部历史数据 */
app.get('/api/history', (req, res) => {
  const data = loadData();
  res.json({ success: true, total: data.length, data });
});

/** 分页查询 */
app.get('/api/history/page', (req, res) => {
  const data = loadData();
  const page = parseInt(req.query.page) || 1;
  const size = parseInt(req.query.size) || 30;
  const start = (page - 1) * size;
  res.json({
    success: true,
    total: data.length,
    page, size,
    data: data.slice(start, start + size),
  });
});

/** 获取最新 N 期 */
app.get('/api/latest', (req, res) => {
  const data = loadData();
  const n = parseInt(req.query.n) || 10;
  res.json({ success: true, data: data.slice(-n).reverse() });
});

/** 按期号查询 */
app.get('/api/issue/:code', (req, res) => {
  const data = loadData();
  const item = data.find(r => r.code === req.params.code);
  res.json({ success: !!item, data: item || null });
});

/** 中奖核对（单注或多注） */
app.post('/api/check', (req, res) => {
  const { tickets, issue } = req.body;
  const data = loadData();
  let draw;
  if (issue) {
    draw = data.find(r => r.code === String(issue));
  } else {
    draw = data[data.length - 1];
  }
  if (!draw) return res.json({ success: false, message: '未找到开奖记录' });

  const results = (tickets || []).map(t => {
    const r = checkPrize(t.red, t.blue, draw.red, draw.blue, draw.prizegrades);
    return { ticket: t, result: r };
  });
  res.json({ success: true, issue: draw.code, results });
});

/** 手动触发数据更新 */
app.post('/api/update', async (req, res) => {
  try {
    const count = await updateData();
    res.json({ success: true, message: '数据已更新', newRecords: count });
  } catch (e) {
    res.json({ success: false, message: e.message });
  }
});

// 静态文件（Web App）
app.use(express.static(path.join(__dirname, '..', 'web')));

// 定时任务：每天 21:30、22:00、23:00 尝试更新（双色球开奖日周二四日 21:15 左右出结果）
const updateJob = schedule.scheduleJob('0 30 21,0 0 22,0 0 23 * * *', async () => {
  const day = new Date().getDay();
  if ([0, 2, 4].includes(day)) {
    console.log('[定时任务] 开始更新开奖数据...');
    try { await updateData(); } catch (e) { console.error('[定时任务] 更新失败:', e.message); }
  }
});

app.listen(PORT, () => {
  console.log(`双色球数据服务已启动: http://localhost:${PORT}`);
  console.log('API 端点:');
  console.log('  GET  /api/history          - 全部历史数据');
  console.log('  GET  /api/history/page     - 分页查询 (?page=1&size=30)');
  console.log('  GET  /api/latest           - 最新N期 (?n=10)');
  console.log('  GET  /api/issue/:code      - 按期号查询');
  console.log('  POST /api/check            - 中奖核对');
  console.log('  POST /api/update           - 手动更新数据');
});
