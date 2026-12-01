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
# 用 Python 打开 URL 并解析，单次解析 + 异常自动重试，避免偶发非 JSON 响应导致崩溃
POLL_SCRIPT='
import sys, time, json, urllib.request
url = sys.argv[1]; token = sys.argv[2]; run_id = sys.argv[3]
max_wait = int(sys.argv[4]); interval = int(sys.argv[5])
elapsed = 0
while True:
    status = conclusion = ""
    for attempt in range(5):
        try:
            req = urllib.request.Request(url + "/actions/runs/" + run_id,
                headers={"Authorization": "token " + token, "Accept": "application/vnd.github+json"})
            with urllib.request.urlopen(req, timeout=30) as r:
                d = json.loads(r.read().decode("utf-8"))
            status = d.get("status", ""); conclusion = d.get("conclusion") or ""
            break
        except Exception as e:
            if attempt == 4:
                print("[%ds] API 读取失败: %s，稍后重试" % (elapsed, e), flush=True)
            time.sleep(3)
    print("[%ds] 状态: %s / 结论: %s" % (elapsed, status, conclusion or "进行中"), flush=True)
    if status == "completed":
        if conclusion == "success":
            print("__SUCCESS__", flush=True); sys.exit(0)
        else:
            print("__FAIL__" + (conclusion or ""), flush=True); sys.exit(2)
    if elapsed >= max_wait:
        print("__TIMEOUT__", flush=True); sys.exit(3)
    time.sleep(interval); elapsed += interval
'
RESULT=$(python3 -c "$POLL_SCRIPT" "$API" "$TOKEN" "$RUN_ID" "$MAX_WAIT" "$INTERVAL") || RC=$?
echo "$RESULT"
if [ "${RC:-0}" = "2" ]; then echo "❌ 构建失败"; exit 2; fi
if [ "${RC:-0}" = "3" ]; then echo "⏰ 等待超时"; exit 3; fi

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

# 下载：API 会 302 到 Azure blob。必须分离 Authorization——
# 若让 curl 带 token 跟随重定向，blob 会因签名头报 403。
# 因此先取 Location（带 token，不跟随），再从 blob 下载（不带 token）。
cd "$OUT_DIR"
HDR=$(mktemp)
curl -s -D "$HDR" -o /dev/null "${AUTH[@]}" --retry 8 --retry-all-errors --retry-delay 2 "$DL_URL"
BLOB_URL=$(tr -d '\r' < "$HDR" | grep -i '^location:' | sed 's/^[Ll]ocation: *//' | tail -1)
rm -f "$HDR"
if [ -z "$BLOB_URL" ]; then
  echo "❌ 无法获取 artifact 实际下载地址"
  exit 5
fi
curl -sL --retry 10 --retry-all-errors --retry-delay 2 -o ipa_artifact.zip "$BLOB_URL"
echo "下载大小: $(wc -c < ipa_artifact.zip) 字节"

# 解压
unzip -o -q ipa_artifact.zip
echo "=== 本地 IPA 文件 ==="
find "$OUT_DIR" -name "*.ipa" -type f -exec ls -lh {} \;
echo "✅ 完成，IPA 位于: $OUT_DIR"
