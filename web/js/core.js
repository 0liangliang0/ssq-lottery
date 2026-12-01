/**
 * 双色球核心算法库
 * 包含：中奖判定、统计分析、号码生成（预测）
 * 纯前端实现，无外部依赖
 */
(function (global) {
  'use strict';

  const SSQCore = {};

  /**
   * 中奖等级判定
   * @param {string[]} userRed - 用户红球（6个，字符串）
   * @param {string} userBlue - 用户蓝球
   * @param {string[]} winRed - 开奖红球（6个）
   * @param {string} winBlue - 开奖蓝球
   * @param {Array} prizegrades - 官方奖级奖金信息（可选，用于浮动奖金）
   * @returns {Object} { level, name, fixedMoney, money, hitRed, hitBlue, desc }
   */
  SSQCore.checkPrize = function (userRed, userBlue, winRed, winBlue, prizegrades) {
    const redSet = new Set(winRed.map(Number));
    const hitRed = userRed.filter(function (n) { return redSet.has(Number(n)); }).length;
    const hitBlue = Number(userBlue) === Number(winBlue) ? 1 : 0;

    let level = 0;
    let name = '未中奖';
    let fixedMoney = 0;

    // 判定规则
    if (hitRed === 6 && hitBlue === 1) {
      level = 1; name = '一等奖';
    } else if (hitRed === 6 && hitBlue === 0) {
      level = 2; name = '二等奖';
    } else if (hitRed === 5 && hitBlue === 1) {
      level = 3; name = '三等奖'; fixedMoney = 3000;
    } else if ((hitRed === 5 && hitBlue === 0) || (hitRed === 4 && hitBlue === 1)) {
      level = 4; name = '四等奖'; fixedMoney = 200;
    } else if ((hitRed === 4 && hitBlue === 0) || (hitRed === 3 && hitBlue === 1)) {
      level = 5; name = '五等奖'; fixedMoney = 10;
    } else if (hitBlue === 1 && hitRed <= 2) {
      level = 6; name = '六等奖'; fixedMoney = 5;
    }

    // 浮动奖金从官方奖级数据读取
    let money = fixedMoney;
    if (prizegrades && (level === 1 || level === 2)) {
      const pg = prizegrades.find(function (p) { return Number(p.type) === level; });
      if (pg && pg.money) {
        const val = String(pg.money).replace(/,/g, '');
        if (/^\d+$/.test(val)) money = parseInt(val, 10);
      }
    }

    return {
      level: level,
      name: name,
      money: money,
      isPrize: level > 0,
      hitRed: hitRed,
      hitBlue: hitBlue,
      desc: level > 0
        ? '中' + hitRed + '红' + (hitBlue ? '+蓝' : '')
        : '中' + hitRed + '红' + (hitBlue ? '+蓝' : '，未达奖级')
    };
  };

  /** 格式化号码为两位字符串 */
  function pad(n) { return String(n).padStart(2, '0'); }

  /** 洗牌（Fisher-Yates） */
  function shuffle(arr) {
    const a = arr.slice();
    for (let i = a.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      const t = a[i]; a[i] = a[j]; a[j] = t;
    }
    return a;
  }

  /**
   * 频率统计：统计历史中每个号码出现次数
   * @param {Array} records - 开奖记录数组
   * @param {number} limit - 只统计最近 N 期（0 表示全部）
   */
  SSQCore.frequency = function (records, limit) {
    const data = limit > 0 ? records.slice(-limit) : records;
    const redCount = new Array(34).fill(0);
    const blueCount = new Array(17).fill(0);
    data.forEach(function (r) {
      r.red.forEach(function (n) { const v = Number(n); if (v >= 1 && v <= 33) redCount[v]++; });
      const b = Number(r.blue); if (b >= 1 && b <= 16) blueCount[b]++;
    });
    return { red: redCount, blue: blueCount, total: data.length };
  };

  /**
   * 遗漏值统计：当前距离上次出现的期数
   */
  SSQCore.omission = function (records) {
    const redOmission = new Array(34).fill(0);
    const blueOmission = new Array(17).fill(0);
    const redSeen = new Array(34).fill(false);
    const blueSeen = new Array(17).fill(false);
    for (let i = records.length - 1; i >= 0; i--) {
      const r = records[i];
      r.red.forEach(function (n) {
        const v = Number(n);
        if (v >= 1 && v <= 33 && !redSeen[v]) { redSeen[v] = true; redOmission[v] = records.length - 1 - i; }
      });
      const b = Number(r.blue);
      if (b >= 1 && b <= 16 && !blueSeen[b]) { blueSeen[b] = true; blueOmission[b] = records.length - 1 - i; }
    }
    // 从未出现过的设为总期数
    for (let i = 1; i <= 33; i++) if (!redSeen[i]) redOmission[i] = records.length;
    for (let i = 1; i <= 16; i++) if (!blueSeen[i]) blueOmission[i] = records.length;
    return { red: redOmission, blue: blueOmission };
  };

  /**
   * 和值/AC值/奇偶比等分析
   */
  SSQCore.analyze = function (records, limit) {
    const data = limit > 0 ? records.slice(-limit) : records;
    let sumTotal = 0, acTotal = 0;
    const sumDist = {};
    data.forEach(function (r) {
      const nums = r.red.map(Number);
      const sum = nums.reduce(function (a, b) { return a + b; }, 0);
      sumTotal += sum;
      const bucket = Math.floor(sum / 10) * 10;
      sumDist[bucket] = (sumDist[bucket] || 0) + 1;
      // AC值 = 不同正差值个数 - (红球数-1)
      const diffs = new Set();
      for (let i = 0; i < nums.length; i++) {
        for (let j = i + 1; j < nums.length; j++) diffs.add(Math.abs(nums[i] - nums[j]));
      }
      acTotal += (diffs.size - (nums.length - 1));
    });
    return {
      count: data.length,
      avgSum: data.length ? (sumTotal / data.length).toFixed(1) : 0,
      avgAC: data.length ? (acTotal / data.length).toFixed(2) : 0,
      sumDist: sumDist
    };
  };

  /**
   * 加权随机选择（按权重）
   */
  function weightedPick(pool, weights, count) {
    const chosen = [];
    const p = pool.slice();
    const w = weights.slice();
    for (let k = 0; k < count && p.length > 0; k++) {
      const total = w.reduce(function (a, b) { return a + b; }, 0);
      let r = Math.random() * total;
      let idx = 0;
      for (; idx < p.length; idx++) {
        r -= w[idx];
        if (r <= 0) break;
      }
      if (idx >= p.length) idx = p.length - 1;
      chosen.push(p[idx]);
      p.splice(idx, 1);
      w.splice(idx, 1);
    }
    return chosen;
  }

  /**
   * 生成号码
   * @param {Array} records - 历史数据
   * @param {Object} options - 生成选项
   *   mode: random|hot|trend|probability|custom
   *   count: 生成注数
   *   mustRed: 必选红球数组
   *   mustBlue: 必选蓝球数组
   *   excludeRed: 排除红球数组
   *   excludeBlue: 排除蓝球数组
   *   redRange: [min,max] 红球范围
   *   blueRange: [min,max] 蓝球范围
   *   sumMin/sumMax: 和值范围
   * @returns {Array} 号码数组 [{red:[], blue:'', sum:n}]
   */
  SSQCore.generate = function (records, options) {
    options = options || {};
    const mode = options.mode || 'random';
    const count = Math.min(Math.max(options.count || 1, 1), 50);
    const recent = records.slice(-100);
    const freqAll = SSQCore.frequency(records, 0);
    const freqRecent = SSQCore.frequency(recent, 0);
    const omission = SSQCore.omission(records);

    // 构建候选池
    let redMin = options.redRange ? Number(options.redRange[0]) : 1;
    let redMax = options.redRange ? Number(options.redRange[1]) : 33;
    let blueMin = options.blueRange ? Number(options.blueRange[0]) : 1;
    let blueMax = options.blueRange ? Number(options.blueRange[1]) : 16;
    redMin = Math.max(1, Math.min(33, redMin));
    redMax = Math.min(33, Math.max(1, redMax));
    blueMin = Math.max(1, Math.min(16, blueMin));
    blueMax = Math.min(16, Math.max(1, blueMax));

    const mustRed = (options.mustRed || []).map(Number).filter(function (n) { return n >= 1 && n <= 33; });
    const mustBlue = (options.mustBlue || []).map(Number).filter(function (n) { return n >= 1 && n <= 16; });
    const exclRed = new Set((options.excludeRed || []).map(Number));
    const exclBlue = new Set((options.excludeBlue || []).map(Number));
    const sumMin = options.sumMin != null ? Number(options.sumMin) : 0;
    const sumMax = options.sumMax != null ? Number(options.sumMax) : 200;

    // 走势跟随选项：{ type: 'red'|'blue', num: 号码, tendency: 'hot'|'cold'|'balanced' }
    const follow = options.follow || null;

    let redPool = [];
    for (let i = redMin; i <= redMax; i++) if (!exclRed.has(i)) redPool.push(i);
    let bluePool = [];
    for (let i = blueMin; i <= blueMax; i++) if (!exclBlue.has(i)) bluePool.push(i);

    // 保证必选号在池中
    mustRed.forEach(function (n) { if (redPool.indexOf(n) < 0) redPool.push(n); });
    mustBlue.forEach(function (n) { if (bluePool.indexOf(n) < 0) bluePool.push(n); });

    if (redPool.length < 6 || bluePool.length < 1) return [];

    const results = [];
    let attempts = 0;
    const maxAttempts = count * 500;

    while (results.length < count && attempts < maxAttempts) {
      attempts++;
      let redSelected, blueSelected;

      if (mode === 'random') {
        redSelected = shuffle(redPool).slice(0, 6);
        blueSelected = shuffle(bluePool)[0];
      } else if (mode === 'hot') {
        // 按全历史频率加权
        const weights = redPool.map(function (n) { return freqAll.red[n] + 1; });
        redSelected = weightedPick(redPool, weights, 6);
        const bw = bluePool.map(function (n) { return freqAll.blue[n] + 1; });
        blueSelected = weightedPick(bluePool, bw, 1)[0];
      } else if (mode === 'trend') {
        // 近期热号 + 冷号回补：权重 = 近期频率*2 + 遗漏值
        const rw = redPool.map(function (n) { return freqRecent.red[n] * 2 + omission.red[n] * 0.5 + 1; });
        redSelected = weightedPick(redPool, rw, 6);
        const bw = bluePool.map(function (n) { return freqRecent.blue[n] * 2 + omission.blue[n] * 0.5 + 1; });
        blueSelected = weightedPick(bluePool, bw, 1)[0];
      } else if (mode === 'probability') {
        // 按全历史概率加权（同 hot，但更平滑）
        const rw = redPool.map(function (n) { return Math.pow(freqAll.red[n] + 1, 1.5); });
        redSelected = weightedPick(redPool, rw, 6);
        const bw = bluePool.map(function (n) { return Math.pow(freqAll.blue[n] + 1, 1.5); });
        blueSelected = weightedPick(bluePool, bw, 1)[0];
      } else if (mode === 'custom') {
        // 用户自定义：按权重偏好 + 必选/排除
        const rw = redPool.map(function (n) {
          if (mustRed.indexOf(n) >= 0) return 10000; // 必选号权重极高
          return (freqAll.red[n] + 1);
        });
        redSelected = weightedPick(redPool, rw, 6);
        const bw = bluePool.map(function (n) {
          if (mustBlue.indexOf(n) >= 0) return 10000;
          return (freqAll.blue[n] + 1);
        });
        blueSelected = weightedPick(bluePool, bw, 1)[0];
      } else if (mode === 'follow' && follow && follow.num) {
        // 走势跟随：目标号码根据倾向决定权重，其余号码按频率加权
        const target = Number(follow.num);
        const tendency = follow.tendency || 'balanced';
        const isRed = follow.type !== 'blue';
        if (isRed) {
          const rw = redPool.map(function (n) {
            if (n === target) {
              // 近期走热 -> 高权重包含；长期遗漏 -> 中权重（回补）；均衡 -> 普通
              if (tendency === 'hot') return 9000;
              if (tendency === 'cold') return 5000;
              return 2000;
            }
            return (freqAll.red[n] + 1);
          });
          redSelected = weightedPick(redPool, rw, 6);
          const bw = bluePool.map(function (n) { return freqRecent.blue[n] * 2 + 1; });
          blueSelected = weightedPick(bluePool, bw, 1)[0];
        } else {
          const rw = redPool.map(function (n) { return freqRecent.red[n] * 2 + omission.red[n] * 0.5 + 1; });
          redSelected = weightedPick(redPool, rw, 6);
          const bw = bluePool.map(function (n) {
            if (n === target) {
              if (tendency === 'hot') return 9000;
              if (tendency === 'cold') return 5000;
              return 2000;
            }
            return freqAll.blue[n] + 1;
          });
          blueSelected = weightedPick(bluePool, bw, 1)[0];
        }
      } else {
        redSelected = shuffle(redPool).slice(0, 6);
        blueSelected = shuffle(bluePool)[0];
      }

      // 走势跟随：目标号强制纳入
      if (mode === 'follow' && follow && follow.num) {
        const target = Number(follow.num);
        if (follow.type !== 'blue') {
          if (redSelected.indexOf(target) < 0) {
            if (redSelected.length >= 6) redSelected[5] = target;
            else redSelected.push(target);
          }
        } else {
          blueSelected = target;
        }
      }

      // 必选号强制纳入
      mustRed.forEach(function (n) {
        if (redSelected.indexOf(n) < 0 && redSelected.length >= 6) redSelected[redSelected.length - 1] = n;
        else if (redSelected.indexOf(n) < 0) redSelected.push(n);
      });
      redSelected = redSelected.slice(0, 6);
      if (mustBlue.length && mustBlue.indexOf(Number(blueSelected)) < 0) blueSelected = mustBlue[0];

      // 去重、排序、校验
      redSelected = Array.from(new Set(redSelected.map(Number)));
      if (redSelected.length !== 6) continue;
      const sum = redSelected.reduce(function (a, b) { return a + b; }, 0);
      if (sum < sumMin || sum > sumMax) continue;

      redSelected.sort(function (a, b) { return a - b; });
      results.push({
        red: redSelected.map(pad),
        blue: pad(Number(blueSelected)),
        sum: sum,
      });
    }

    return results;
  };

  /**
   * 查询单个号码最近 N 期的走势轨迹
   * @returns {Array} [{code, date, hit}] 按期号升序
   */
  SSQCore.numberTrend = function (records, type, num, periods) {
    const data = records.slice(-periods);
    return data.map(function (r) {
      const hit = type === 'blue'
        ? Number(r.blue) === Number(num)
        : r.red.some(function (n) { return Number(n) === Number(num); });
      return { code: r.code, date: r.date, hit: hit };
    });
  };

  /**
   * 分析号码走势倾向
   * @returns {Object} { tendency, recentHit, totalHit, maxOmission, currentOmission }
   */
  SSQCore.analyzeTendency = function (trend) {
    const recent = trend.slice(-10);
    const recentHit = recent.filter(function (t) { return t.hit; }).length;
    const totalHit = trend.filter(function (t) { return t.hit; }).length;
    // 当前遗漏：从末尾往前数连续未出现的期数
    let currentOmission = 0;
    for (let i = trend.length - 1; i >= 0; i--) {
      if (trend[i].hit) break;
      currentOmission++;
    }
    // 最大遗漏
    let maxOmission = 0, streak = 0;
    trend.forEach(function (t) {
      if (t.hit) { maxOmission = Math.max(maxOmission, streak); streak = 0; }
      else streak++;
    });
    maxOmission = Math.max(maxOmission, streak);
    let tendency = 'balanced';
    if (recentHit >= 4) tendency = 'hot';
    else if (currentOmission >= Math.max(8, maxOmission * 0.7)) tendency = 'cold';
    return {
      tendency: tendency,
      tendencyName: tendency === 'hot' ? '近期走热' : tendency === 'cold' ? '长期遗漏' : '走势均衡',
      recentHit: recentHit,
      totalHit: totalHit,
      currentOmission: currentOmission,
      maxOmission: maxOmission,
    };
  };

  /** 计算当前期距（推荐下一期号） */
  SSQCore.nextIssue = function (records) {
    if (!records.length) return '';
    const last = records[records.length - 1].code;
    const year = parseInt(last.substring(0, 4), 10);
    const no = parseInt(last.substring(4), 10) + 1;
    return String(year) + String(no).padStart(3, '0');
  };

  global.SSQCore = SSQCore;
})(typeof window !== 'undefined' ? window : globalThis);
