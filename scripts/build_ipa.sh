#!/bin/bash
# ============================================================
# 双色球选号助手 - 免签名 IPA 打包脚本
#
# 产出未签名的 IPA，供你用自己的工具（AltStore / Sideloadly /
# TrollStore / 爱思助手等）重新签名后安装。无需 Apple 开发者账号。
#
# 运行环境：macOS + Xcode（必须在 Mac 上执行）
# 用法：
#   cd flutter
#   bash ../scripts/build_ipa.sh
# ============================================================
set -e

echo "============================================"
echo " 双色球选号助手 - 免签名 IPA 打包"
echo "============================================"

# 检查环境
if [[ "$OSTYPE" != "darwin"* ]]; then
  echo "❌ 错误：此脚本必须在 macOS 上运行"
  echo "   你在 Linux/Windows 上？请改用 GitHub Actions 云端构建（见 docs/BUILD_IPA_GITHUB_ACTIONS.md）"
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

cd "$(dirname "$0")/../flutter"

echo "📦 步骤 1/4：获取依赖"
flutter pub get

echo "📦 步骤 2/4：安装 CocoaPods 依赖"
cd ios && pod install --repo-update && cd ..

echo "📦 步骤 3/4：构建 iOS App（不签名）"
flutter build ios --release --no-codesign

echo "📦 步骤 4/4：手动打包为 IPA"
APP_PATH="build/ios/iphoneos/Runner.app"
if [ ! -d "$APP_PATH" ]; then
  echo "❌ 未找到构建产物: $APP_PATH"
  exit 1
fi
mkdir -p build/ios/ipa/Payload
rm -rf build/ios/ipa/Payload/*
cp -R "$APP_PATH" build/ios/ipa/Payload/
cd build/ios/ipa
zip -qry ssq-lottery-unsigned.ipa Payload
cd ../..

IPA_PATH="$(pwd)/build/ios/ipa/ssq-lottery-unsigned.ipa"
echo "============================================"
echo "✅ 打包完成！"
echo "IPA 文件：$IPA_PATH"
echo ""
echo "下一步：用你自己的工具签名安装，例如："
echo "  • AltStore / Sideloadly（免费 Apple ID 签名）"
echo "  • TrollStore（永久签名，需 TrollStore 环境）"
echo "  • 爱思助手 / 其他签名工具"
echo "============================================"
