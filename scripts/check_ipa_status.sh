#!/bin/bash
# 检查 GitHub Actions 上 IPA 构建状态
# 用法: ./scripts/check_ipa_status.sh
# 结果同时输出到 stdout 和 /workspace/ssq-app/ipa_status.txt

set -e
APP_DIR="/workspace/ssq-app"
TOKEN_FILE="$APP_DIR/.gh_token"
RESULT_FILE="$APP_DIR/ipa_status.txt"
REPO="0liangliang0/ssq-lottery"
NOW=$(date '+%Y-%m-%d %H:%M:%S')

log() {
  echo "$1"
  echo "$1" >> "$RESULT_FILE"
}

if [ ! -f "$TOKEN_FILE" ]; then
  log "[$NOW] ❌ 未找到 token 文件: $TOKEN_FILE"
  exit 1
fi
TOKEN=$(cat "$TOKEN_FILE")

echo "[$NOW] === IPA 构建状态检查 ===" > "$RESULT_FILE"

RESP=$(curl -s -H "Authorization: token $TOKEN" \
  -H "Accept: application/vnd.github+json" \
  --retry 5 --retry-delay 2 --retry-all-errors \
  "https://api.github.com/repos/$REPO/actions/runs?per_page=10" 2>&1)

python3 - "$RESP" "$NOW" "$RESULT_FILE" << 'PYEOF'
import sys, json
resp, now, result_file = sys.argv[1], sys.argv[2], sys.argv[3]

def out(msg):
    print(msg)
    with open(result_file, 'a') as f:
        f.write(msg + '\n')

try:
    d = json.loads(resp)
except Exception as e:
    out(f"[{now}] ❌ API 响应解析失败: {e}")
    sys.exit(0)

total = d.get('total_count', 0)
runs = d.get('workflow_runs', [])
ipa_runs = [r for r in runs if 'IPA' in r.get('name', '') or 'ipa' in r.get('name', '').lower()]

if total == 0:
    out(f"[{now}] ⏳ 暂无任何 Actions 运行记录")
    out("   提示: 需先在仓库配置签名 Secrets 并手动触发「构建 iOS IPA」工作流")
    sys.exit(0)

if not ipa_runs:
    out(f"[{now}] ⏳ 共有 {total} 次运行，但均非 IPA 构建工作流")
    sys.exit(0)

r = ipa_runs[0]
status = r.get('status', 'unknown')
conclusion = r.get('conclusion')
created = r.get('created_at', '')
url = r.get('html_url', '')
status_cn = {
    'queued': '排队中', 'in_progress': '构建中', 'completed': '已完成',
    'waiting': '等待中', 'requested': '已请求'
}.get(status, status)

if status == 'completed':
    if conclusion == 'success':
        out(f"[{now}] ✅ IPA 构建成功！")
        out(f"   下载: 仓库 Actions → 该次运行 → Artifacts → ssq-lottery-ipa")
    elif conclusion == 'failure':
        out(f"[{now}] ❌ IPA 构建失败")
        out(f"   常见原因: 签名 Secrets 未配置/证书过期/Bundle ID 不匹配")
    else:
        out(f"[{now}] ⚠️  IPA 构建结束，结论: {conclusion}")
else:
    out(f"[{now}] 🔄 IPA {status_cn}（{status}）")

out(f"   触发时间: {created}")
out(f"   详情: {url}")
PYEOF
