#!/bin/bash
# 等待 GitHub Actions IPA 构建完成，并把 IPA 下载到本地
# 用法: bash scripts/download_ipa.sh [run_id]
#   run_id 可选，不传则自动取最新一次 IPA 构建

set -e
APP_DIR="/workspace/ssq-app"
TOKEN=$(cat "$APP_DIR/.gh_token")
REPO="0liangliang0/ssq-lottery"
OUT_DIR="$APP_DIR/output/ipa"
RUN_ID="${1:-}"

API="https://api.github.com/repos/$REPO"
AUTH=(-H "Authorization: token $TOKEN" -H "Accept: application/vnd.github+json")

mkdir -p "$OUT_DIR"

# 若未指定 run_id，取最新一次 IPA 构建
if [ -z "$RUN_ID" ]; then
  RUN_ID=$(curl -s "${AUTH[@]}" --retry 5 --retry-all-errors --retry-delay 2 \
    "$API/actions/runs?per_page=10" | \
    python3 -c "
import sys,json
d=json.load(sys.stdin)
for r in d.get('workflow_runs',[]):
    if 'IPA' in r.get('name',''):
        print(r['id']); break
")
fi

if [ -z "$RUN_ID" ]; then
  echo "❌ 未找到 IPA 构建记录"
  exit 1
fi
echo "📌 监控构建: $RUN_ID"

# 轮询等待构建完成（最多 20 分钟）
MAX_WAIT=1200
ELAPSED=0
INTERVAL=20
while true; do
  RESP=$(curl -s "${AUTH[@]}" --retry 5 --retry-all-errors --retry-delay 2 "$API/actions/runs/$RUN_ID")
  STATUS=$(echo "$RESP" | python3 -c "import sys,json; print(json.load(sys.stdin).get('status',''))")
  CONCLUSION=$(echo "$RESP" | python3 -c "import sys,json; print(json.load(sys.stdin).get('conclusion') or '')")

  echo "[$ELAPSED s] 状态: $STATUS / 结论: ${CONCLUSION:-进行中}"

  if [ "$STATUS" = "completed" ]; then
    if [ "$CONCLUSION" = "success" ]; then
      echo "✅ 构建成功"
      break
    else
      echo "❌ 构建失败 (conclusion=$CONCLUSION)"
      exit 2
    fi
  fi

  if [ "$ELAPSED" -ge "$MAX_WAIT" ]; then
    echo "⏰ 等待超时（${MAX_WAIT}s），构建仍未完成"
    exit 3
  fi
  sleep $INTERVAL
  ELAPSED=$((ELAPSED + INTERVAL))
done

# 获取 artifact 下载链接
echo "=== 获取 IPA 产物 ==="
ART=$(curl -s "${AUTH[@]}" --retry 5 --retry-all-errors --retry-delay 2 "$API/actions/runs/$RUN_ID/artifacts")
DL_URL=$(echo "$ART" | python3 -c "
import sys,json
d=json.load(sys.stdin)
arts=d.get('artifacts',[])
ipa=[a for a in arts if 'ipa' in a['name'].lower()]
if not ipa: ipa=arts
if ipa:
    print(ipa[0].get('archive_download_url',''))
")

if [ -z "$DL_URL" ]; then
  echo "❌ 未找到 IPA artifact"
  exit 4
fi
echo "下载链接: $DL_URL"

# 下载（API 会 302 到实际存储，跟随重定向）
cd "$OUT_DIR"
curl -sL "${AUTH[@]}" --retry 5 --retry-all-errors --retry-delay 2 \
  -o ipa_artifact.zip "$DL_URL"
echo "下载大小: $(wc -c < ipa_artifact.zip) 字节"

# 解压
unzip -o -q ipa_artifact.zip
echo "=== 本地 IPA 文件 ==="
find "$OUT_DIR" -name "*.ipa" -type f -exec ls -lh {} \;
echo "✅ 完成，IPA 位于: $OUT_DIR"
