# 上传到 GitHub

代码已准备好，由于当前环境未登录 GitHub，请按以下步骤自行推送（Token 不经过对话，最安全）。

---

## 方式 A：使用 GitHub CLI（推荐）

### 1. 登录 GitHub

```bash
gh auth login
# 选择 GitHub.com → HTTPS → 浏览器登录（或粘贴 Token）
```

### 2. 创建仓库并推送

```bash
cd /path/to/ssq-app

# 初始化 git（如尚未初始化）
git init
git add .
git commit -m "feat: 双色球智能选号助手 - Web/PWA + Flutter 双版本"

# 创建远程仓库并推送（把 YOUR_USERNAME 换成你的用户名）
gh repo create ssq-lottery --public --source=. --remote=origin --push
```

---

## 方式 B：使用 Personal Access Token

### 1. 生成 Token

访问 https://github.com/settings/tokens → **Generate new token (classic)**
勾选 `repo` 权限，生成后复制 Token（只显示一次）。

### 2. 创建仓库并推送

```bash
cd /path/to/ssq-app
git init
git add .
git commit -m "feat: 双色球智能选号助手"

# 在 GitHub 网页上先创建一个空仓库 ssq-lottery，然后：
git remote add origin https://github.com/YOUR_USERNAME/ssq-lottery.git
git branch -M main
git push -u origin main
# 提示输入密码时，粘贴 Token（不是账号密码）
```

---

## 方式 C：使用 GitHub Desktop（图形界面）

1. 打开 GitHub Desktop → File → Add Local Repository → 选择 `ssq-app` 目录
2. 点击 "Publish repository" → 填写仓库名 → 选择 Public/Private → Publish

---

## 部署为在线 Web App（可选）

推送后启用 GitHub Pages，让别人直接访问 Web 版：

```bash
# 仓库 Settings → Pages → Source 选择 main 分支 / docs 文件夹
# 或者用 gh 命令
gh api repos/YOUR_USERNAME/ssq-lottery/pages -X POST \
  -f source='{"branch":"main","path":"/web"}' \
  -H "Accept: application/vnd.github+json"
```

启用后访问：`https://YOUR_USERNAME.github.io/ssq-lottery/`

> 提示：如果用 `/web` 作为 Pages 根目录，需先把 web 目录内容移到仓库根目录，或在 Settings 里指定 path。

---

## 推送后：自动构建 IPA

代码里已包含云端打包工作流（`.github/workflows/build_ipa.yml`）。推送成功后：

1. 按 [BUILD_IPA_GITHUB_ACTIONS.md](BUILD_IPA_GITHUB_ACTIONS.md) 配置 5 个签名 Secrets
2. 仓库 → **Actions** → **构建 iOS IPA** → **Run workflow**
3. 约 5–10 分钟后，在运行结果页下载 `ssq-lottery-ipa` 产物

这样无需 Mac 即可得到 IPA。

---

## 检查清单

- [ ] git 已初始化并 commit（项目已 commit，工作区干净）
- [ ] 远程仓库已创建
- [ ] 代码已 push 成功
- [ ] 已配置签名 Secrets
- [ ] 已触发 Actions 构建并下载 IPA
- [ ] （可选）GitHub Pages 已启用
