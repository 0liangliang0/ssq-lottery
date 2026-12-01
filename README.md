# 🎯 双色球智能选号助手

一款功能完整的双色球选号 App，提供全量历史数据、趋势分析、智能预测和中奖自动核对。包含 **Web/PWA 版**（可立即使用）和 **Flutter 版**（可打包 iOS/Android）。

---

## ✨ 功能特性

| 功能 | 说明 |
|------|------|
| 📊 全量历史数据 | 2003 年至今 **3503 期**完整开奖数据，支持定时自动更新 |
| 📈 趋势分析 | 号码频率分布图、热号/冷号遗漏排行、和值走势、AC 值统计 |
| 🔍 号码走势筛选 | 单号码近 N 期出现轨迹时间线、当前/最大遗漏、自动判定走热/遗漏倾向；历史数据按和值、奇偶比、大小比筛选 |
| 🎲 智能预测 | 6 种生成策略：纯随机、热号优先、趋势分析、概率加权、自定义条件、**走势跟随**（按筛选号码及倾向生成，可追热或冷号回补） |
| 🎫 购彩管理 | 加入购彩单、开奖后自动核对、自动备注奖级与奖金金额 |
| 🎨 深浅外观 | 自动跟随系统深色模式，也可在设置中手动切换浅色/深色/跟随系统 |
| 🎬 启动动画 | 幸运中奖视频启动画面，可跳过，设置中可开关；Web 端自动降级为动画回退图 |
| 📱 多端支持 | Web/PWA（添加到主屏幕）+ Flutter（iOS/Android） |

---

## 📁 项目结构

```
ssq-app/
├── web/                    # Web/PWA 版（主交付，可直接使用）
│   ├── index.html          # 主页面
│   ├── css/style.css       # 样式
│   ├── js/
│   │   ├── core.js         # 核心算法（中奖判定/统计/生成）
│   │   ├── app.js          # 应用交互逻辑
│   │   └── vendor/         # 本地化 Chart.js
│   ├── data/               # 历史数据 JSON
│   ├── manifest.json       # PWA 配置
│   ├── sw.js               # Service Worker（离线缓存）
│   └── icon-*.png          # PWA 图标
├── flutter/                # Flutter 版（iOS/Android 源码）
│   ├── lib/
│   │   ├── main.dart
│   │   ├── models/         # 数据模型
│   │   ├── services/       # 核心服务
│   │   ├── screens/        # 页面
│   │   └── widgets/        # 通用组件
│   ├── ios/                # iOS 工程配置
│   ├── android/            # Android 工程配置
│   └── assets/data/        # 内置历史数据
├── server/                 # Node.js 数据服务（可选）
│   ├── index.js            # API 服务 + 定时任务
│   └── update.js           # 数据更新模块
├── scripts/
│   ├── fetch_data.py       # 历史数据抓取合并脚本
│   └── build_ipa.sh        # iOS IPA 一键打包脚本（macOS）
├── data/                   # 原始数据
├── docs/
│   └── BUILD_IPA.md        # IPA 打包详细指南
└── README.md
```

---

## 🚀 快速开始

### Web/PWA 版（立即可用）

```bash
cd web
python3 -m http.server 8080
# 浏览器打开 http://localhost:8080
```

手机使用：部署到任意静态托管（GitHub Pages / Vercel / Netlify），用手机浏览器打开后"添加到主屏幕"即可像 App 一样使用。

### 数据更新（可选后端）

```bash
cd server
npm install
npm start
# 服务运行在 http://localhost:3000
# 每天 21:30/22:00/23:00 开奖后自动更新数据
```

前端会自动检测本地服务，若运行则拉取最新数据。

### 重新抓取历史数据

```bash
pip3 install requests beautifulsoup4
python3 scripts/fetch_data.py
```

### Flutter 版

```bash
cd flutter
flutter pub get
flutter run                    # 运行
flutter build apk --release    # 打包 Android
flutter build ios --release    # 打包 iOS（需 macOS）
```

iOS IPA 打包详见 [docs/BUILD_IPA.md](docs/BUILD_IPA.md)

---

## 🎯 中奖规则

| 奖级 | 条件 | 奖金 |
|------|------|------|
| 一等奖 | 6 红 + 1 蓝 | 浮动（通常 500 万+，从官方数据读取） |
| 二等奖 | 6 红 + 0 蓝 | 浮动（从官方数据读取） |
| 三等奖 | 5 红 + 1 蓝 | ¥3,000 |
| 四等奖 | 5红+0蓝 / 4红+1蓝 | ¥200 |
| 五等奖 | 4红+0蓝 / 3红+1蓝 | ¥10 |
| 六等奖 | 0~2红 + 1蓝 | ¥5 |

---

## 📡 数据来源

- **2003-2012**：中彩网往期回顾
- **2013 至今**：中国福彩网官方 API（含权威奖级奖金数据）

数据合并脚本以官方数据优先，总计 3503 期。

---

## ⚠️ 免责声明

彩票有风险，投注需谨慎。本工具仅供数据分析与技术演示，**任何预测算法都无法保证中奖**，请理性对待，切勿沉迷。
