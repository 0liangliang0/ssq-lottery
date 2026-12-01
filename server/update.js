/**
 * 数据更新模块
 * 从福彩官方 API 拉取最新数据，增量合并到本地数据文件
 */
const fs = require('fs');
const path = require('path');
const https = require('https');

const DATA_FILE = path.join(__dirname, '..', 'data', 'ssq_history.json');
const API_URL = 'https://www.cwl.gov.cn/cwl_admin/front/cwlkj/search/kjxx/findDrawNotice?name=ssq&issueCount=100';

/** HTTPS GET（忽略证书验证） */
function httpsGet(url) {
  return new Promise((resolve, reject) => {
    https.get(url, {
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Referer': 'https://www.cwl.gov.cn/',
      },
      rejectUnauthorized: false,
    }, res => {
      let body = '';
      res.on('data', chunk => body += chunk);
      res.on('end', () => {
        try { resolve(JSON.parse(body)); }
        catch (e) { reject(new Error('JSON 解析失败: ' + e.message)); }
      });
    }).on('error', reject);
  });
}

/** 更新数据，返回新增期数 */
async function updateData() {
  const json = await httpsGet(API_URL);
  if (json.state !== 0 || !Array.isArray(json.result)) {
    throw new Error('官方 API 返回异常: ' + (json.message || '未知错误'));
  }

  let local = [];
  try {
    const raw = fs.readFileSync(DATA_FILE, 'utf-8');
    const parsed = JSON.parse(raw);
    local = Array.isArray(parsed) ? parsed : (parsed.data || []);
  } catch (e) {
    throw new Error('读取本地数据失败: ' + e.message);
  }

  const existing = new Set(local.map(r => r.code));
  let added = 0;

  json.result.forEach(item => {
    const code = String(item.code);
    if (existing.has(code)) {
      // 已存在，更新奖级奖金信息（浮动奖金可能后续更新）
      const localItem = local.find(r => r.code === code);
      if (localItem && item.prizegrades) {
        localItem.prizegrades = item.prizegrades.map(pg => ({
          type: pg.type, num: pg.typenum, money: pg.typemoney,
        }));
      }
      return;
    }
    const date = String(item.date || '').replace(/\([^)]*\)/g, '').trim();
    local.push({
      code,
      date,
      red: String(item.red).split(',').map(s => s.trim()),
      blue: String(item.blue).trim(),
      sales: item.sales,
      poolmoney: item.poolmoney,
      prizegrades: (item.prizegrades || []).map(pg => ({
        type: pg.type, num: pg.typenum, money: pg.typemoney,
      })),
      source: 'cwl',
    });
    added++;
  });

  local.sort((a, b) => a.code.localeCompare(b.code));

  const output = {
    meta: {
      name: '双色球历史开奖数据',
      total: local.length,
      updated_at: new Date().toISOString(),
      sources: ['中彩网 (2003-2012)', '中国福彩网官方 API (2013至今)'],
    },
    data: local,
  };
  fs.writeFileSync(DATA_FILE, JSON.stringify(output), 'utf-8');

  // 同步到 web 和 flutter
  const webFile = path.join(__dirname, '..', 'web', 'data', 'ssq_history.json');
  const flutterFile = path.join(__dirname, '..', 'flutter', 'assets', 'data', 'ssq_history.json');
  const slim = {
    meta: output.meta,
    data: local.map(r => {
      const o = { code: r.code, date: r.date, red: r.red, blue: r.blue };
      if (r.prizegrades) o.prizegrades = r.prizegrades;
      return o;
    }),
  };
  [webFile, flutterFile].forEach(f => {
    try { fs.writeFileSync(f, JSON.stringify(slim), 'utf-8'); } catch (e) { /* 忽略 */ }
  });

  console.log(`[更新] 完成，新增 ${added} 期，当前共 ${local.length} 期`);
  return added;
}

module.exports = { updateData };

// 直接运行时执行更新
if (require.main === module) {
  updateData().then(n => console.log(`新增 ${n} 期`)).catch(e => {
    console.error('更新失败:', e.message);
    process.exit(1);
  });
}
