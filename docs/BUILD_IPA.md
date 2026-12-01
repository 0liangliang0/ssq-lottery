# iOS IPA 打包指南

> 当前项目在 Linux 沙箱中开发，**无法直接生成 IPA**。iOS 安装包必须在 **macOS + Xcode** 环境下签名打包。本文档提供完整的打包步骤。

---

## 前提条件

| 项目 | 要求 |
|------|------|
| 操作系统 | macOS (建议 macOS 12+) |
| Xcode | Xcode 14+ （App Store 或开发者网站下载） |
| Flutter | Flutter SDK 3.0+ |
| 开发者账号 | Apple Developer（免费账号可真机调试，付费账号 ¥688/年可上架/分发） |

---

## 方式一：一键脚本打包（推荐）

### 1. 配置签名信息

打开 `flutter/ios/Runner.xcworkspace`（用 Xcode），选择 `Runner` target → `Signing & Capabilities`：

- 勾选 **Automatically manage signing**
- Team 选择你的 Apple Developer 账号
- Bundle Identifier 改为你的唯一标识（如 `com.yourname.ssq.lottery`）

### 2. 修改导出配置

编辑 `flutter/ios/ExportOptions.plist`，将 `YOUR_TEAM_ID` 替换为你的 Team ID：

```xml
<key>teamID</key>
<string>你的TEAM_ID</string>
```

### 3. 执行打包脚本

```bash
cd ssq-app/flutter
chmod +x ../scripts/build_ipa.sh
BUNDLE_ID=com.yourname.ssq.lottery TEAM_ID=你的TEAM_ID ../scripts/build_ipa.sh
```

打包完成后，IPA 位于：`flutter/ios/build/ipa/Runner.ipa`

---

## 方式二：Xcode 图形界面打包

### 步骤 1：打开项目

```bash
open ssq-app/flutter/ios/Runner.xcworkspace
```

### 步骤 2：配置签名

1. 左侧选中 `Runner` 项目 → `Runner` target
2. `Signing & Capabilities` 标签
3. Team 选择你的开发者账号
4. Bundle Identifier 填写唯一标识

### 步骤 3：归档

1. 顶部设备选择器选择 **Any iOS Device (arm64)**（**不要选模拟器**）
2. 菜单 `Product` → `Archive`
3. 等待归档完成，Organizer 窗口弹出

### 步骤 4：导出 IPA

1. 在 Organizer 中选中刚生成的 Archive
2. 点击 `Distribute App`
3. 选择分发方式：
   - **Development** — 真机调试安装
   - **Ad Hoc** — 分发给指定设备（最多100台）
   - **App Store** — 上架 App Store
4. 按向导完成签名，导出 IPA

---

## 方式三：命令行快速打包（真机调试用）

如果只想装到自己手机上测试，用免费开发者账号即可：

```bash
cd ssq-app/flutter
flutter build ios --release

cd ios
xcodebuild -workspace Runner.xcworkspace \
  -scheme Runner \
  -configuration Release \
  -archivePath build/Runner.xcarchive \
  archive

xcodebuild -exportArchive \
  -archivePath build/Runner.xcarchive \
  -exportPath build/ipa \
  -exportOptionsPlist ExportOptions.plist
```

然后通过 Xcode → Devices and Simulators → 添加 IPA 到手机，或用 `ios-deploy` 安装：

```bash
ios-deploy --bundle build/ipa/Runner.ipa
```

---

## 安装到手机

| 方式 | 说明 |
|------|------|
| Xcode 真机安装 | 数据线连接手机，Xcode → Window → Devices and Simulators → 拖入 IPA |
| 爱思助手/AltStore | 第三方工具安装 IPA |
| TestFlight | 付费账号上传 App Store Connect 后通过 TestFlight 分发 |
| App Store | 付费账号审核通过后上架 |

---

## 常见问题

**Q: 打包时报 "No signing certificate" 错误？**
A: 在 Xcode → Preferences → Accounts 登录 Apple ID，下载签名证书和描述文件。

**Q: Bundle Identifier 冲突？**
A: 改成全球唯一标识，如 `com.你的名字.ssq.lottery`。

**Q: 免费开发者账号能打包吗？**
A: 可以真机调试安装，但 IPA 7 天后会过期需重签；无法上架 App Store。

**Q: 无法在 Linux 上打包吗？**
A: 不行。IPA 签名依赖 Apple 的 codesign 工具和 Xcode，只能在 macOS 上完成。这也是为什么本方案同时提供了可立即使用的 Web/PWA 版本。
