/**
 * 双色球选号助手 - 应用主逻辑
 */
(function () {
  'use strict';

  const STORAGE_KEY = 'ssq_tickets_v1';
  const HISTORY_FILE = 'data/ssq_history.json';
  const SERVER_API = 'http://localhost:3000';

  let historyData = [];       // 全部历史数据（升序）
  let generatedNumbers = [];  // 当前生成的号码
  let currentMode = 'random';
  let currentCount = 5;
  let currentPage = 1;
  const PAGE_SIZE = 20;
  let charts = {};

  // ===== DOM 工具 =====
  const $ = function (id) { return document.getElementById(id); };
  function el(tag, cls, html) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (html != null) e.innerHTML = html;
    return e;
  }
  function pad(n) { return String(n).padStart(2, '0'); }
  function toast(msg) {
    const t = $('toast');
    t.textContent = msg;
    t.classList.add('show');
    clearTimeout(t._timer);
    t._timer = setTimeout(function () { t.classList.remove('show'); }, 2200);
  }

  // ===== 号码球渲染 =====
  function ballHTML(num, type, small) {
    return '<span class="lottery-ball ' + type + (small ? ' small' : '') + '">' + pad(num) + '</span>';
  }
  function ballsRowHTML(red, blue, small) {
    let html = '<div class="balls">';
    red.forEach(function (n) { html += ballHTML(n, 'red', small); });
    html += '<span class="plus">+</span>' + ballHTML(blue, 'blue', small) + '</div>';
    return html;
  }

  // ===== 数据加载 =====
  async function loadData() {
    try {
      const resp = await fetch(HISTORY_FILE + '?t=' + Date.now());
      const json = await resp.json();
      historyData = json.data || [];
      renderLatest();
      renderNextIssue();
      // 尝试从服务器更新（如果服务在运行）
      tryUpdateFromServer();
    } catch (e) {
      console.error('数据加载失败:', e);
      toast('数据加载失败，请刷新页面');
    }
  }

  /** 尝试从本地服务器拉取最新数据（可选） */
  async function tryUpdateFromServer() {
    try {
      const controller = new AbortController();
      const timer = setTimeout(function () { controller.abort(); }, 2000);
      const resp = await fetch(SERVER_API + '/api/latest?n=100', { signal: controller.signal });
      clearTimeout(timer);
      if (!resp.ok) return;
      const json = await resp.json();
      if (!json.success || !Array.isArray(json.data)) return;
      const existing = new Set(historyData.map(function (r) { return r.code; }));
      json.data.forEach(function (item) {
        if (!existing.has(item.code)) {
          historyData.push({
            code: item.code, date: item.date, red: item.red, blue: item.blue,
            prizegrades: item.prizegrades,
          });
          existing.add(item.code);
        }
      });
      historyData.sort(function (a, b) { return a.code.localeCompare(b.code); });
      renderLatest();
      renderNextIssue();
    } catch (e) { /* 服务器未启动，忽略 */ }
  }

  /** 手动更新按钮 */
  async function manualUpdate() {
    toast('正在检查更新...');
    const before = historyData.length;
    await tryUpdateFromServer();
    const after = historyData.length;
    if (after > before) {
      renderAll();
      toast('已更新 ' + (after - before) + ' 期新数据');
    } else {
      toast('已是最新数据');
    }
  }

  function renderLatest() {
    if (!historyData.length) return;
    const last = historyData[historyData.length - 1];
    $('latestIssue').textContent = '第 ' + last.code + ' 期';
    $('latestBalls').innerHTML = ballsRowHTML(last.red, last.blue);
    $('latestDate').textContent = '开奖日期: ' + last.date;
  }

  function renderNextIssue() {
    $('nextIssue').textContent = '下期: ' + (window.SSQCore ? SSQCore.nextIssue(historyData) : '--');
  }

  // ===== Tab 切换 =====
  function initTabs() {
    document.querySelectorAll('.nav-tab').forEach(function (btn) {
      btn.addEventListener('click', function () {
        document.querySelectorAll('.nav-tab').forEach(function (b) { b.classList.remove('active'); });
        document.querySelectorAll('.tab-panel').forEach(function (p) { p.classList.remove('active'); });
        btn.classList.add('active');
        $('tab-' + btn.dataset.tab).classList.add('active');
        if (btn.dataset.tab === 'trend') renderTrend();
        if (btn.dataset.tab === 'history') renderHistoryTable();
        if (btn.dataset.tab === 'tickets') renderTickets();
      });
    });
  }

  // ===== 选号页 =====
  function initPredict() {
    // 模式按钮
    document.querySelectorAll('.mode-btn').forEach(function (btn) {
      btn.addEventListener('click', function () {
        document.querySelectorAll('.mode-btn').forEach(function (b) { b.classList.remove('active'); });
        btn.classList.add('active');
        currentMode = btn.dataset.mode;
        $('customPanel').classList.toggle('hidden', currentMode !== 'custom');
        $('normalCount').classList.toggle('hidden', currentMode === 'custom');
      });
    });

    // 注数按钮
    document.querySelectorAll('.count-btn').forEach(function (btn) {
      btn.addEventListener('click', function () {
        document.querySelectorAll('.count-btn').forEach(function (b) { b.classList.remove('active'); });
        btn.classList.add('active');
        currentCount = parseInt(btn.dataset.count, 10);
      });
    });

    $('generateBtn').addEventListener('click', generateNumbers);
    $('addAllBtn').addEventListener('click', function () {
      if (!generatedNumbers.length) { toast('请先生成号码'); return; }
      generatedNumbers.forEach(function (n) { addTicket(n.red, n.blue); });
      toast('已加入 ' + generatedNumbers.length + ' 注到购彩单');
    });
  }

  function parseList(str) {
    return (str || '').split(/[,，\s]+/).map(function (s) { return s.trim(); }).filter(function (s) { return /^\d{1,2}$/.test(s); }).map(Number);
  }

  function generateNumbers() {
    if (!historyData.length) { toast('数据尚未加载完成'); return; }
    let options = { mode: currentMode, count: currentCount };
    if (currentMode === 'custom') {
      options.count = parseInt($('customCount').value) || 5;
      options.redRange = [parseInt($('redMin').value), parseInt($('redMax').value)];
      options.blueRange = [parseInt($('blueMin').value), parseInt($('blueMax').value)];
      options.mustRed = parseList($('mustRed').value);
      options.mustBlue = parseList($('mustBlue').value);
      options.excludeRed = parseList($('excludeRed').value);
      options.excludeBlue = parseList($('excludeBlue').value);
      options.sumMin = parseInt($('sumMin').value) || 0;
      options.sumMax = parseInt($('sumMax').value) || 200;
    }
    generatedNumbers = SSQCore.generate(historyData, options);
    renderGenerated();
    if (!generatedNumbers.length) toast('条件太严格，未能生成号码，请放宽条件');
  }

  function renderGenerated() {
    const list = $('generatedList');
    list.innerHTML = '';
    if (!generatedNumbers.length) {
      list.appendChild(el('div', 'empty-state', '点击上方"生成号码"开始选号'));
      return;
    }
    generatedNumbers.forEach(function (n, i) {
      const left = el('div', 'balls-wrap');
      left.style.flex = '1';
      left.innerHTML = ballsRowHTML(n.red, n.blue);
      const meta = el('div', 'meta');
      meta.innerHTML = '<span style="font-size:11px;color:#999">和值 ' + n.sum + '</span>';
      const addBtn = el('button', 'add-btn', '+ 加入');
      addBtn.addEventListener('click', function () {
        addTicket(n.red, n.blue);
        addBtn.textContent = '已加入';
        addBtn.classList.add('added');
        addBtn.disabled = true;
      });
      const row = el('div', 'number-item');
      row.style.cssText = 'display:flex;align-items:center;gap:8px;padding:12px;background:#fafafa;border-radius:10px;border:1px solid #e0e0e0';
      row.appendChild(left);
      row.appendChild(meta);
      row.appendChild(addBtn);
      list.appendChild(row);
    });
  }

  // ===== 购彩记录 =====
  function loadTickets() {
    try {
      return JSON.parse(localStorage.getItem(STORAGE_KEY) || '[]');
    } catch (e) { return []; }
  }
  function saveTickets(tickets) {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(tickets));
  }
  function addTicket(red, blue) {
    const tickets = loadTickets();
    tickets.push({
      id: Date.now() + '_' + Math.random().toString(36).slice(2, 6),
      red: red.slice(), blue: blue,
      issue: SSQCore.nextIssue(historyData),  // 购买时期号（预测下期）
      addedAt: new Date().toISOString(),
      checked: false,
    });
    saveTickets(tickets);
  }

  /** 核对所有购彩记录 */
  function checkAllTickets() {
    const tickets = loadTickets();
    let changed = false;
    tickets.forEach(function (t) {
      if (t.checked) return;
      // 查找购买时期号对应的开奖结果
      const draw = historyData.find(function (r) { return r.code === t.issue; });
      if (draw) {
        const result = SSQCore.checkPrize(t.red, t.blue, draw.red, draw.blue, draw.prizegrades);
        t.checked = true;
        t.result = result;
        t.drawIssue = draw.code;
        changed = true;
      }
    });
    if (changed) saveTickets(tickets);
    return tickets;
  }

  function renderTickets() {
    const tickets = checkAllTickets();
    const list = $('ticketList');
    list.innerHTML = '';
    if (!tickets.length) {
      list.appendChild(el('div', 'empty-state', '还没有购彩记录，去"智能选号"生成号码并加入吧'));
      $('ticketSummary').textContent = '';
      return;
    }
    const wonCount = tickets.filter(function (t) { return t.result && t.result.isPrize; }).length;
    const totalMoney = tickets.reduce(function (s, t) { return s + ((t.result && t.result.money) || 0); }, 0);
    $('ticketSummary').textContent = '共 ' + tickets.length + ' 注' + (wonCount ? ' · 中奖 ' + wonCount + ' 注 · ¥' + totalMoney : '');

    tickets.slice().reverse().forEach(function (t) {
      const card = el('div', 'ticket-card' + (t.result && t.result.isPrize ? ' won' : ''));
      const header = el('div', 'ticket-header');
      header.innerHTML = '<span class="ticket-meta">购彩期号: ' + t.issue + '</span>' +
        '<span class="ticket-meta">' + new Date(t.addedAt).toLocaleDateString('zh-CN') + '</span>';
      card.appendChild(header);
      const balls = el('div', 'ticket-balls');
      balls.innerHTML = ballsRowHTML(t.red, t.blue, true);
      card.appendChild(balls);

      let resultHTML;
      if (t.checked && t.result) {
        if (t.result.isPrize) {
          resultHTML = '<div class="ticket-result won">🎉 ' + t.result.name + ' · ' +
            (t.result.money > 0 ? '奖金 ¥' + t.result.money.toLocaleString() : '奖金待公布') +
            ' · ' + t.result.desc + '</div>';
        } else {
          resultHTML = '<div class="ticket-result lost">未中奖 · ' + t.result.desc + '</div>';
        }
      } else {
        resultHTML = '<div class="ticket-result pending">⏳ 等待开奖核对...</div>';
      }
      card.appendChild(el('div', '', resultHTML));
      const actions = el('div', 'ticket-actions');
      const del = el('button', 'delete-btn', '删除');
      del.addEventListener('click', function () {
        const all = loadTickets().filter(function (x) { return x.id !== t.id; });
        saveTickets(all);
        renderTickets();
        toast('已删除');
      });
      actions.appendChild(del);
      card.appendChild(actions);
      list.appendChild(card);
    });
  }

  // ===== 趋势分析页 =====
  function renderTrend() {
    if (!historyData.length) return;
    const range = parseInt($('trendRange').value, 10);
    const data = range > 0 ? historyData.slice(-range) : historyData;
    const freq = SSQCore.frequency(data, 0);

    // 红球频率柱状图
    const redLabels = [], redVals = [];
    for (let i = 1; i <= 33; i++) { redLabels.push(pad(i)); redVals.push(freq.red[i]); }
    if (charts.freq) charts.freq.destroy();
    charts.freq = new Chart($('freqChart'), {
      type: 'bar',
      data: {
        labels: redLabels,
        datasets: [{
          label: '红球出现次数',
          data: redVals,
          backgroundColor: redVals.map(function (v, i) {
            return v >= Math.max.apply(null, redVals) * 0.8 ? '#c62828' : '#ef9a9a';
          }),
          borderRadius: 3,
        }],
      },
      options: {
        responsive: true, maintainAspectRatio: false,
        plugins: { legend: { display: false } },
        scales: { y: { beginAtZero: true, ticks: { precision: 0 } }, x: { ticks: { font: { size: 9 } } } },
      },
    });

    // 热号排行
    const hotRank = [];
    for (let i = 1; i <= 33; i++) hotRank.push({ num: i, count: freq.red[i] });
    hotRank.sort(function (a, b) { return b.count - a.count; });
    const hotBox = $('hotRanking');
    hotBox.innerHTML = '';
    hotRank.slice(0, 12).forEach(function (item, idx) {
      hotBox.appendChild(el('div', 'rank-item',
        '<span class="rank-num">' + (idx + 1) + '</span>' +
        '<span class="rank-ball" style="background:#c62828">' + pad(item.num) + '</span>' +
        '<span class="rank-count">' + item.count + '次</span>'));
    });

    // 冷号遗漏排行
    const omission = SSQCore.omission(historyData);
    const coldRank = [];
    for (let i = 1; i <= 33; i++) coldRank.push({ num: i, omit: omission.red[i] });
    coldRank.sort(function (a, b) { return b.omit - a.omit; });
    const coldBox = $('coldRanking');
    coldBox.innerHTML = '';
    coldRank.slice(0, 12).forEach(function (item, idx) {
      coldBox.appendChild(el('div', 'rank-item',
        '<span class="rank-num">' + (idx + 1) + '</span>' +
        '<span class="rank-ball" style="background:#1565c0">' + pad(item.num) + '</span>' +
        '<span class="rank-count">遗漏' + item.omit + '期</span>'));
    });

    renderSumChart();
    renderOverview();
  }

  function renderSumChart() {
    const n = parseInt($('sumRange').value, 10);
    const data = historyData.slice(-n);
    const sums = data.map(function (r) { return r.red.reduce(function (a, b) { return a + Number(b); }, 0); });
    if (charts.sum) charts.sum.destroy();
    charts.sum = new Chart($('sumChart'), {
      type: 'line',
      data: {
        labels: data.map(function (r) { return r.code.slice(-3); }),
        datasets: [{
          label: '和值', data: sums, borderColor: '#c62828',
          backgroundColor: 'rgba(198,40,40,0.1)', fill: true,
          tension: 0.3, pointRadius: 2, borderWidth: 2,
        }],
      },
      options: {
        responsive: true, maintainAspectRatio: false,
        plugins: { legend: { display: false } },
        scales: { y: { beginAtZero: false }, x: { ticks: { font: { size: 9 }, maxTicksLimit: 10 } } },
      },
    });
  }

  function renderOverview() {
    const analysis = SSQCore.analyze(historyData, 100);
    const freq = SSQCore.frequency(historyData, 100);
    const hotRed = Object.keys(freq.red).filter(function (k) { return Number(k) >= 1 && Number(k) <= 33; })
      .sort(function (a, b) { return freq.red[b] - freq.red[a]; })[0];
    const hotBlue = Object.keys(freq.blue).filter(function (k) { return Number(k) >= 1 && Number(k) <= 16; })
      .sort(function (a, b) { return freq.blue[b] - freq.blue[a]; })[0];
    const stats = [
      { label: '总开奖期数', value: historyData.length },
      { label: '近100期平均和值', value: analysis.avgSum },
      { label: '近100期平均AC值', value: analysis.avgAC },
      { label: '近100期最热红球', value: pad(hotRed) },
      { label: '近100期最热蓝球', value: pad(hotBlue) },
      { label: '数据起始', value: historyData.length ? historyData[0].date.slice(0, 4) : '-' },
    ];
    const box = $('overviewStats');
    box.innerHTML = '';
    stats.forEach(function (s) {
      box.appendChild(el('div', 'stat-item',
        '<div class="stat-value" style="font-size:18px">' + s.value + '</div>' +
        '<div class="stat-label">' + s.label + '</div>'));
    });
  }

  // ===== 历史数据页 =====
  function renderHistoryTable() {
    const tbody = $('historyTableBody');
    tbody.innerHTML = '';
    const total = historyData.length;
    const totalPages = Math.ceil(total / PAGE_SIZE);
    if (currentPage > totalPages) currentPage = totalPages;
    const start = (currentPage - 1) * PAGE_SIZE;
    const pageData = historyData.slice().reverse().slice(start, start + PAGE_SIZE);
    pageData.forEach(function (r) {
      const tr = el('tr');
      let ballsHTML = '<div class="table-balls">';
      r.red.forEach(function (n) { ballsHTML += '<span class="mini-ball" style="background:#c62828">' + pad(n) + '</span>'; });
      ballsHTML += '</div>';
      tr.innerHTML = '<td>' + r.code + '</td><td>' + r.date + '</td><td>' + ballsHTML + '</td>' +
        '<td><span class="mini-ball" style="background:#1565c0">' + pad(r.blue) + '</span></td>' +
        '<td>' + r.red.reduce(function (a, b) { return a + Number(b); }, 0) + '</td>';
      tbody.appendChild(tr);
    });
    $('pageInfo').textContent = '第 ' + currentPage + ' / ' + totalPages + ' 页 (共' + total + '期)';
    $('prevPage').disabled = currentPage <= 1;
    $('nextPage').disabled = currentPage >= totalPages;
  }

  function initHistory() {
    $('prevPage').addEventListener('click', function () { if (currentPage > 1) { currentPage--; renderHistoryTable(); } });
    $('nextPage').addEventListener('click', function () { currentPage++; renderHistoryTable(); });
    $('searchBtn').addEventListener('click', function () {
      const q = $('searchIssue').value.trim();
      if (!q) { toast('请输入期号'); return; }
      const item = historyData.find(function (r) { return r.code === q || r.code.slice(-5) === q; });
      if (!item) { toast('未找到该期号'); return; }
      const idx = historyData.findIndex(function (r) { return r.code === item.code; });
      currentPage = Math.floor((historyData.length - 1 - idx) / PAGE_SIZE) + 1;
      renderHistoryTable();
      toast('已定位到第 ' + item.code + ' 期');
    });
  }

  // ===== 初始化 =====
  function renderAll() {
    renderLatest();
    renderNextIssue();
  }

  async function init() {
    initTabs();
    initPredict();
    initHistory();
    $('updateBtn').addEventListener('click', manualUpdate);
    $('trendRange').addEventListener('change', renderTrend);
    $('sumRange').addEventListener('change', renderSumChart);
    await loadData();
    checkAllTickets(); // 启动时自动核对
  }

  document.addEventListener('DOMContentLoaded', init);
})();
