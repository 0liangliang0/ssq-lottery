/**
 * 双色球选号助手 - 应用主逻辑
 */
(function () {
  'use strict';

  const STORAGE_KEY = 'ssq_tickets_v1';
  const SETTINGS_KEY = 'ssq_settings_v1';
  const HISTORY_FILE = 'data/ssq_history.json';
  const SERVER_API = 'http://localhost:3000';

  let historyData = [];       // 全部历史数据（升序）
  let generatedNumbers = [];  // 当前生成的号码
  let currentMode = 'random';
  let currentCount = 5;
  let currentPage = 1;
  const PAGE_SIZE = 20;
  let charts = {};

  // 设置：theme(light/dark/auto), splash(bool)
  let settings = { theme: 'auto', splash: true };
  // 走势跟随目标号码
  let followTarget = null;    // { type, num, tendency }
  // 历史页筛选后的数据
  let filteredHistory = null;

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

  // ===== 设置与主题 =====
  function loadSettings() {
    try {
      const saved = JSON.parse(localStorage.getItem(SETTINGS_KEY) || '{}');
      settings = Object.assign({ theme: 'auto', splash: true }, saved);
    } catch (e) { /* 使用默认值 */ }
  }
  function saveSettings() {
    localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
  }
  function applyTheme() {
    const root = document.documentElement;
    if (settings.theme === 'auto') {
      root.removeAttribute('data-theme');
    } else {
      root.setAttribute('data-theme', settings.theme);
    }
    // 更新设置页分段按钮状态
    document.querySelectorAll('#themeSegment button').forEach(function (b) {
      b.classList.toggle('active', b.dataset.themeVal === settings.theme);
    });
  }

  // ===== 启动画面视频 =====
  function closeSplash() {
    const splash = $('splash');
    if (!splash || splash.classList.contains('hidden')) return;
    const video = $('splashVideo');
    try { video.pause(); } catch (e) {}
    splash.classList.add('fade-out');
    setTimeout(function () { splash.classList.add('hidden'); splash.classList.remove('fade-out'); }, 500);
  }
  function playSplash() {
    const splash = $('splash');
    const video = $('splashVideo');
    if (!splash || !video) return;
    splash.classList.remove('hidden', 'fade-out');
    video.currentTime = 0;
    const p = video.play();
    if (p && p.catch) p.catch(function () { /* 自动播放被阻止时等待用户交互 */ });
    // 视频结束或最长 5 秒后自动关闭
    video.onended = closeSplash;
    clearTimeout(video._timer);
    video._timer = setTimeout(closeSplash, 5000);
  }
  function maybePlaySplash() {
    if (settings.splash) playSplash();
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
      // 数据加载后初始化走势筛选（依赖历史数据）
      initBallNumSelect();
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
        $('followPanel').classList.toggle('hidden', currentMode !== 'follow');
        $('normalCount').classList.toggle('hidden', currentMode === 'custom' || currentMode === 'follow');
        if (currentMode === 'follow') updateFollowTargetDisplay();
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
    if (currentMode === 'follow') {
      if (!followTarget) { toast('请先在「趋势分析 → 号码走势筛选」中选择一个号码'); return; }
      options.count = currentCount;
      options.follow = followTarget;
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

  // ===== 走势筛选 =====
  function initBallNumSelect() {
    const type = $('filterBallType').value;
    const max = type === 'red' ? 33 : 16;
    const sel = $('filterBallNum');
    sel.innerHTML = '';
    for (let i = 1; i <= max; i++) {
      const opt = document.createElement('option');
      opt.value = String(i);
      opt.textContent = pad(i);
      sel.appendChild(opt);
    }
    // 默认选中一个号码（option 的 value 是纯数字字符串）
    const defaultVal = type === 'red' ? '8' : '6';
    sel.value = defaultVal;
    if (!sel.value) sel.value = '1'; // 兜底
    renderNumberTrend();
  }

  let selectedTendency = null; // 用户在筛选chip上选择的倾向

  function renderNumberTrend() {
    if (!historyData.length) return;
    const type = $('filterBallType').value;
    const num = parseInt($('filterBallNum').value, 10);
    const periods = parseInt($('filterPeriods').value, 10);
    const trend = SSQCore.numberTrend(historyData, type, num, periods);
    const analysis = SSQCore.analyzeTendency(trend);
    // 若用户没手动选倾向，自动分析
    const tendency = selectedTendency || analysis.tendency;

    // 时间线
    const timeline = $('trendTimeline');
    timeline.innerHTML = '';
    trend.forEach(function (t) {
      const cell = el('div', 'timeline-cell' + (t.hit ? (type === 'blue' ? ' hit-blue' : ' hit') : ''));
      cell.textContent = t.hit ? '●' : '·';
      cell.title = t.code + ' ' + t.date + (t.hit ? ' 出现' : ' 未出现');
      timeline.appendChild(cell);
    });

    // 结果信息
    const info = $('filterResult');
    info.innerHTML =
      '<div><b>' + pad(num) + '</b> ' + (type === 'red' ? '红球' : '蓝球') +
      ' · 近 ' + periods + ' 期出现 <b>' + analysis.totalHit + '</b> 次' +
      ' · 近10期出现 <b>' + analysis.recentHit + '</b> 次</div>' +
      '<div style="margin-top:6px">当前遗漏 <b>' + analysis.currentOmission + '</b> 期' +
      ' · 历史最大遗漏 <b>' + analysis.maxOmission + '</b> 期' +
      ' · 自动判定：<span style="color:var(--red);font-weight:600">' + analysis.tendencyName + '</span></div>';

    // 更新跟随目标
    followTarget = { type: type, num: num, tendency: tendency, analysis: analysis };
    updateFollowTargetDisplay();
  }

  function updateFollowTargetDisplay() {
    const targetEl = $('followTarget');
    if (!targetEl) return;
    if (!followTarget) {
      targetEl.textContent = '未选择';
      return;
    }
    const tn = followTarget.tendency === 'hot' ? '走热追热' :
               followTarget.tendency === 'cold' ? '冷号回补' : '均衡';
    targetEl.textContent = (followTarget.type === 'red' ? '红' : '蓝') + ' ' +
      pad(followTarget.num) + '（' + tn + '）';
  }

  function initTrendFilter() {
    $('filterBallType').addEventListener('change', initBallNumSelect);
    $('filterBallNum').addEventListener('change', function () { selectedTendency = null; renderNumberTrend(); });
    $('filterPeriods').addEventListener('change', function () { selectedTendency = null; renderNumberTrend(); });
    document.querySelectorAll('.filter-chip[data-tendency]').forEach(function (chip) {
      chip.addEventListener('click', function () {
        selectedTendency = chip.dataset.tendency;
        document.querySelectorAll('.filter-chip[data-tendency]').forEach(function (c) { c.classList.remove('active'); });
        chip.classList.add('active');
        renderNumberTrend();
      });
    });
    $('useForPredict').addEventListener('click', function () {
      // 切到选号页并选中"走势跟随"
      document.querySelector('.nav-tab[data-tab="predict"]').click();
      document.querySelector('.mode-btn[data-mode="follow"]').click();
      toast('已应用走势跟随：' + $('followTarget').textContent);
    });
    initBallNumSelect();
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
  /** 根据和值/奇偶比/大小比筛选历史数据 */
  function applyHistoryFilter() {
    const sumF = $('histSumFilter').value;
    const oddF = $('histOddFilter').value;
    const sizeF = $('histSizeFilter').value;
    if (sumF === '0' && oddF === '0' && sizeF === '0') {
      filteredHistory = null;
      return;
    }
    filteredHistory = historyData.filter(function (r) {
      const nums = r.red.map(Number);
      const sum = nums.reduce(function (a, b) { return a + b; }, 0);
      // 和值
      if (sumF === 'low' && sum >= 80) return false;
      if (sumF === 'mid' && (sum < 80 || sum > 120)) return false;
      if (sumF === 'high' && sum <= 120) return false;
      // 奇偶比（奇球数-偶球数）
      if (oddF !== '0') {
        const odd = nums.filter(function (n) { return n % 2 === 1; }).length;
        const even = 6 - odd;
        if (odd + '-' + even !== oddF) return false;
      }
      // 大小比（大球>=17 数-小球数）
      if (sizeF !== '0') {
        const big = nums.filter(function (n) { return n >= 17; }).length;
        const small = 6 - big;
        if (big + '-' + small !== sizeF) return false;
      }
      return true;
    });
  }

  function renderHistoryTable() {
    const tbody = $('historyTableBody');
    tbody.innerHTML = '';
    applyHistoryFilter();
    const source = filteredHistory || historyData;
    const total = source.length;
    const infoEl = $('filterCountInfo');
    if (filteredHistory) {
      infoEl.innerHTML = '筛选结果：<b>' + total + '</b> 期（占 ' + (total / historyData.length * 100).toFixed(1) + '%）';
    } else {
      infoEl.innerHTML = '';
    }
    const totalPages = Math.max(1, Math.ceil(total / PAGE_SIZE));
    if (currentPage > totalPages) currentPage = totalPages;
    const start = (currentPage - 1) * PAGE_SIZE;
    const pageData = source.slice().reverse().slice(start, start + PAGE_SIZE);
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
    ['histSumFilter', 'histOddFilter', 'histSizeFilter'].forEach(function (id) {
      $(id).addEventListener('change', function () { currentPage = 1; renderHistoryTable(); });
    });
    $('resetFilter').addEventListener('click', function () {
      $('histSumFilter').value = '0';
      $('histOddFilter').value = '0';
      $('histSizeFilter').value = '0';
      currentPage = 1;
      renderHistoryTable();
      toast('筛选已重置');
    });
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

  // ===== 设置页 =====
  function initSettings() {
    document.querySelectorAll('#themeSegment button').forEach(function (btn) {
      btn.addEventListener('click', function () {
        settings.theme = btn.dataset.themeVal;
        saveSettings();
        applyTheme();
        toast('主题已切换为' + (settings.theme === 'auto' ? '跟随系统' : settings.theme === 'dark' ? '深色' : '浅色'));
      });
    });
    $('splashSwitch').checked = settings.splash;
    $('splashSwitch').addEventListener('change', function () {
      settings.splash = $('splashSwitch').checked;
      saveSettings();
      toast(settings.splash ? '启动动画已开启' : '启动动画已关闭');
    });
    $('previewSplash').addEventListener('click', playSplash);
    $('settingsUpdate').addEventListener('click', manualUpdate);
  }

  function updateSettingsInfo() {
    const el = $('settingsDataInfo');
    if (el && historyData.length) {
      el.textContent = '共 ' + historyData.length + ' 期 · 最新 ' + historyData[historyData.length - 1].code;
    }
  }

  // ===== 初始化 =====
  function renderAll() {
    renderLatest();
    renderNextIssue();
  }

  async function init() {
    loadSettings();
    applyTheme();
    initTabs();
    initPredict();
    initTrendFilter();
    initHistory();
    initSettings();
    $('updateBtn').addEventListener('click', manualUpdate);
    $('trendRange').addEventListener('change', renderTrend);
    $('sumRange').addEventListener('change', renderSumChart);
    $('splashSkip').addEventListener('click', closeSplash);
    await loadData();
    updateSettingsInfo();
    checkAllTickets(); // 启动时自动核对
    maybePlaySplash(); // 启动画面（若开启）
  }

  document.addEventListener('DOMContentLoaded', init);
})();
