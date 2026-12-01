#!/bin/bash
# ============================================================
# 双色球选号助手 - iOS IPA 一键打包脚本
# 运行环境：macOS + Xcode（必须在 Mac 上执行）
# 用法：
#   1. 配置好签名（见 BUILD_IPA.md）
#   2. cd flutter && chmod +x ../scripts/build_ipa.sh
#   3. ../scripts/build_ipa.sh
# ============================================================
set -e

echo "============================================"
echo " 双色球选号助手 - IPA 打包"
echo "============================================"

# 检查环境
if [[ "$OSTYPE" != "darwin"* ]]; then
  echo "❌ 错误：此脚本必须在 macOS 上运行"
  exit 1
fi

if ! command -v xcodebuild &> /dev/null; then
  echo "❌ 错误：未找到 xcodebuild，请安装 Xcode"
  exit 1
fi

if ! command -v flutter &> /dev/null; then
  echo "❌ 错误：未找到 flutter，请安装 Flutter SDK"
  exit 1
fi

# 配置区（请根据你的开发者账号修改）
BUNDLE_ID="${BUNDLE_ID:-com.example.ssq.lottery}"
TEAM_ID="${TEAM_ID:-YOUR_TEAM_ID}"
SIGNING_METHOD="${SIGNING_METHOD:-development}"  # development / distribution / app-store
PROVISIONING_PROFILE="${PROVISIONING_PROFILE:-}"

cd "$(dirname "$0")/../flutter"

echo "📦 步骤 1/5：清理旧构建"
flutter clean

echo "📦 步骤 2/5：获取依赖"
flutter pub get

echo "📦 步骤 3/5：构建 iOS Release 包"
flutter build ios --release --no-codesign

echo "📦 步骤 4/5：配置签名"
if [ -n "$PROVISIONING_PROFILE" ]; then
  echo "使用指定描述文件: $PROVISIONING_PROFILE"
fi

# 使用 ExportOptions.plist 导出
EXPORT_PLIST="ios/ExportOptions.plist"
if [ ! -f "$EXPORT_PLIST" ]; then
  echo "⚠️  未找到 $EXPORT_PLIST，使用默认配置"
fi

echo "📦 步骤 5/5：归档并导出 IPA"
cd ios
xcodebuild -workspace Runner.xcworkspace \
  -scheme Runner \
  -configuration Release \
  -archivePath build/Runner.xcarchive \
  clean archive \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID"

xcodebuild -exportArchive \
  -archivePath build/Runner.xcarchive \
  -exportPath build/ipa \
  -exportOptionsPlist ExportOptions.plist

echo "============================================"
echo "✅ 打包完成！"
echo "IPA 文件位置：ios/build/ipa/Runner.ipa"
echo "============================================"
