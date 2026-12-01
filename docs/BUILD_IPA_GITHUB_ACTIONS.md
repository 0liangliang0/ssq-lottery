# 用 GitHub Actions 自动构建 IPA

当前代码所在环境是 **Linux**，无法原生编译 iOS IPA（IPA 必须在 **macOS + Xcode** 上签名打包）。本项目已配置好 **GitHub Actions 云端打包工作流**：代码推送到 GitHub 后，由 GitHub 提供的 macOS 运行器自动构建出 IPA，无需你拥有 Mac。

---

## 一、工作原理

`.github/workflows/build_ipa.yml` 定义了打包流程：

```
推送代码/Tag  →  GitHub macOS 运行器  →  安装 Flutter + 导入签名证书
             →  flutter build ipa  →  上传 IPA 产物  →  你在网页下载
```

---

## 二、前置准备（只需一次）

### 1. 加入 Apple Developer 计划（个人 99 美元/年）

没有开发者账号也能**构建**，但生成的 IPA 只能安装到已注册设备（development 签名），且需提供证书与描述文件。

### 2. 准备签名材料

在 Apple Developer 后台创建：

- **开发证书**（iOS App Development）→ 导出为 `.p12` 文件，设置密码
- **App ID**（Bundle ID，如 `com.example.ssq.lottery`）
- **描述文件**（Provisioning Profile，Development）→ `.mobileprovision` 文件

### 3. 转成 Base64（在 Mac 终端执行）

```bash
# P12 证书
base64 -i Certificates.p12 -o cert_base64.txt

# 描述文件
base64 -i profile.mobileprovision -o profile_base64.txt
```

### 4. 配置 GitHub Secrets

仓库页面 → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**，添加：

| Secret 名称 | 值 |
|------------|----|
| `SIGNING_CERTIFICATE_P12_BASE64` | 上一步 cert_base64.txt 的内容 |
| `SIGNING_CERTIFICATE_PASSWORD` | P12 证书密码 |
| `PROVISIONING_PROFILE_BASE64` | 上一步 profile_base64.txt 的内容 |
| `TEAM_ID` | Apple Developer Team ID（如 `ABCDE12345`） |
| `BUNDLE_ID` | App Bundle ID（如 `com.example.ssq.lottery`） |

> ⚠️ Secrets 是加密存储的，不会暴露在代码或日志中。

---

## 三、触发构建

**方式 A（推荐）：手动触发**

1. 打开仓库 → **Actions** 标签
2. 左侧选择 **构建 iOS IPA**
3. 点击 **Run workflow** → 选择分支 → **Run workflow**

**方式 B：推送 Tag 自动触发**

```bash
git tag v1.1.0
git push origin v1.1.0
```

---

## 四、下载 IPA

构建完成后（约 5–10 分钟）：

1. 进入该次 Actions 运行详情页
2. 页面底部 **Artifacts** 区域找到 `ssq-lottery-ipa`
3. 点击下载（需登录 GitHub），解压得到 `.ipa` 文件

---

## 五、安装 IPA

- ** development 签名**：用 Xcode 或 Apple Configurator 安装到已注册设备
- ** ad-hoc / App Store 签名**：可分发或通过 TestFlight 安装

如需 Ad-hoc 或 App Store 分发，把 `ExportOptions.plist` 里的 `method` 改为 `ad-hoc` 或 `app-store`，并准备对应类型的描述文件。

---

## 六、常见问题

| 问题 | 解决 |
|------|------|
| 构建失败 `No signing certificate` | 检查 Secrets 是否正确，证书是否过期 |
| `Provisioning profile doesn't match bundle ID` | 确认 BUNDLE_ID 与描述文件中的 App ID 一致 |
| Flutter 版本不兼容 | 修改 workflow 中的 `flutter-version` |
| 想改 App 名称 | 修改 `ios/Runner/Info.plist` 的 `CFBundleDisplayName` |
