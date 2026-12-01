# 用 GitHub Actions 构建免签名 IPA

当前代码所在环境是 **Linux**，无法原生编译 iOS IPA（IPA 必须在 macOS + Xcode 上编译）。本项目已配置 **GitHub Actions 云端构建工作流**：代码推送到 GitHub 后，由 GitHub 的 macOS 运行器编译并产出一个**未签名的 IPA**，你拿到后用自己的工具重新签名安装。

**全程不需要 Apple 开发者账号、不需要证书、不需要配置任何 Secrets。**

---

## 一、工作原理

`.github/workflows/build_ipa.yml` 流程：

```
手动触发/推送Tag → GitHub macOS 运行器 → 安装 Flutter + Pods
                 → flutter build ios --no-codesign → 手动打包 Payload 为 IPA
                 → 上传 IPA 产物 → 你下载后自行签名安装
```

产物是**未签名**的 `ssq-lottery-unsigned.ipa`，不含任何开发者签名，需自行签名。

---

## 二、触发构建

**方式 A（推荐）：手动触发**

1. 打开仓库 https://github.com/0liangliang0/ssq-lottery → **Actions** 标签
2. 左侧选择 **构建 iOS IPA（免签名）**
3. 点击 **Run workflow** → 选分支 `main` → **Run workflow**

**方式 B：推送 Tag 自动触发**

```bash
git tag v1.1.0
git push origin v1.1.0
```

---

## 三、下载 IPA

构建约 5–10 分钟。完成后：

1. 进入该次 Actions 运行详情页
2. 页面底部 **Artifacts** 区域找到 `ssq-lottery-ipa-unsigned`
3. 点击下载（需登录 GitHub），解压得到 `ssq-lottery-unsigned.ipa`

---

## 四、自行签名安装（关键）

下载的是**未签名** IPA，需用自己的工具签名。常见方案：

### 方案 1：AltStore / Sideloadly（免费 Apple ID，推荐）
- 用你自己的 Apple ID（免费即可）签名，7 天有效，到期重签
- 电脑装 AltStore 或 Sideloadly → 连接手机 → 导入 IPA → 输入 Apple ID → 签名安装

### 方案 2：TrollStore（永久签名，无需重签）
- 适合已安装 TrollStore 的设备
- 用「TrollStore」App 打开 IPA → 自动安装，永久有效不吊销

### 方案 3：爱思助手 / 其他签名工具
- 用企业证书签名后安装，或直接用数据线安装

---

## 五、常见问题

| 问题 | 解决 |
|------|------|
| 构建失败 `No signing certificate` | 不应出现——本流程已用 `--no-codesign`，若出现请检查工作流是否被改动 |
| 安装时提示「未受信任的企业级开发者」 | 设置 → 通用 → VPN与设备管理 → 信任你的签名证书 |
| 7 天后 App 打不开 | 免费签名 7 天到期，用 AltStore/Sideloadly 重签；或用 TrollStore 永久签名 |
| 想改 App 名称 | 修改 `flutter/ios/Runner/Info.plist` 的 `CFBundleDisplayName` |
| 想在自己 Mac 上构建 | 执行 `bash scripts/build_ipa.sh`（同样免签名） |
| Flutter 版本不兼容 | 修改 workflow 中的 `flutter-version` |

---

## 六、说明

- 免签名 IPA **无法上架 App Store**，仅供个人签名安装使用
- 签名与分发由你自行负责，本项目仅提供编译产物
- 定时跟进任务已配置，每 5 分钟自动检查构建状态并推送结果
