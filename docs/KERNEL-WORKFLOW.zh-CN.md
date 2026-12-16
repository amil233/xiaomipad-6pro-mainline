# 内核工作流（git + b4）

状态：2026-12-16。面向 `linux/` 主线工作区（`master` 已同步到
`d74658b96e25`，v7.4-rc7 之后）和后续上游补丁。
`b4` 已安装在 `~/.local/bin/b4`（0.16.0），但当前 shell 的 `PATH` 没包含
`~/.local/bin`，所以直接敲 `b4` 会找不到命令。

> 遵守工作区 `AGENTS.md`：不在本机编译内核/镜像，不 push。本文的命令只做
> 版本管理、patch 生成和发送；编译交给 CI 或上游 0-day。

## 1. 环境

```sh
# 当前 shell
export PATH="$HOME/.local/bin:$PATH"
b4 --version          # 0.16.0

# 永久生效：把下面一行加到 ~/.profile 或 ~/.bashrc
export PATH="$HOME/.local/bin:$PATH"
```

检查 git 身份：

```sh
git config --global user.name
git config --global user.email
```

### 1.1 邮箱：不需要“纯文本邮箱”这种特殊账号

“纯文本”是**邮件格式**，不是邮箱类型。内核邮件列表拒收 HTML 邮件；
`git send-email` 和 `b4` 默认发 `text/plain`，所以只要你的邮箱能通过 SMTP
或本地 MTA 发纯文本邮件即可。你不需要为了“纯文本”单独注册一个特殊服务。

但建议用一个**专用地址**，而不是日常混用的邮箱：

- 能收列表回复；`b4` 的 web 端点也要用它做验证；
- 支持 SMTP 提交（或本机 `msmtp`/`sendmail`）；
- 发件人名字和地址稳定，和 `git config user.name/user.email` 一致；
- 不用 HTML 签名、不自动加公司免责声明。

本工作区选定 **163 邮箱 + 网易 SMTP**（`smtp.163.com`）。要点：

- 163 不接受账户密码登录 SMTP，必须在网页版「设置 → POP3/SMTP/IMAP」
  开启 SMTP 服务，并生成**客户端授权密码**；把它当密码用。
- 端口用 **465 + SSL**（`smtpEncryption = ssl`）最稳；587 是 STARTTLS，
  163 也支持，但部分网络会拦。
- 发件人必须和登录账号一致，否则 163 会改写或拒发。
- 163 对批量收件人较敏感；先发给自己/单个列表，再逐步加 Cc。

其他可选方式（备用）：

| 方式 | 说明 |
|---|---|
| 本机 `msmtp` + 任意邮箱 | `sendemail.sendmailCmd = msmtp`，b4 直接调用本地 MTA，不用在 git 配置里放密码。 |
| b4 web 端点 | 不配 SMTP；用邮箱接验证码/确认信。适合先跑通流程，也适合 SMTP 被拦时。 |

订阅列表：至少订阅你发补丁的列表，否则 review 可能到不了你的收件箱。
按改动选，不要全订阅：

- `linux-arm-msm@vger.kernel.org`（SoC/板级）
- `linux-kernel@vger.kernel.org`（通用）
- `devicetree@vger.kernel.org`（DTS/binding）
- `alsa-devel@alsa-project.org`（音频）
- `dri-devel@lists.freedesktop.org`（显示/GPU）
- `linux-media@vger.kernel.org`（相机/视频）
- `linux-usb@vger.kernel.org`、`linux-pm@vger.kernel.org`、`linux-bluetooth@vger.kernel.org`、`netdev@vger.kernel.org`

`b4 prep -c` 会根据 MAINTAINERS 和历史记录生成 To/Cc，但订阅仍然必要。

`git send-email` 目前**没装**（`git: 'send-email' is not a git command`），
但我们用 `b4 send`，不需要它。

163 的配置（在 `linux/` 里执行，只影响这个仓库；也可以加 `--global`）：

```sh
cd /home/ubuntu/linux_kernel_git/linux

git config user.name  "Your Real Name"
git config user.email "you@163.com"

git config sendemail.smtpServer      smtp.163.com
git config sendemail.smtpServerPort  465
git config sendemail.smtpEncryption  ssl
git config sendemail.smtpUser        you@163.com
git config sendemail.from            "Your Real Name <you@163.com>"
git config sendemail.confirm         auto

# 建议：用户名/邮箱只对本仓库生效，避免影响 kernel-ark 的提交身份
```

密码（授权码）不要写进 `~/.gitconfig`。两种放法：

```sh
# 1) 交给 git credential（桌面 keyring）
git config --global credential.helper libsecret   # 或 cache --timeout=3600
# 第一次发送时 b4 会调用 git credential fill，按提示输入授权码

# 2) 或放 ~/.authinfo（权限 600）
machine smtp.163.com login you@163.com password <授权码>
```

`b4` 在 `sendemail.smtpUser` 有值、`smtpPass` 为空时会调用
`git credential fill`；所以配置到上面为止即可。`b4` 没有必须先写的
`~/.b4-config`，它读 git 的 `sendemail.*` 和 `user.*`。

第一次发送先自测：

```sh
b4 send --reflect          # 只发给自己，检查走通
b4 send --dry-run -o /tmp/mailcheck   # 只生成邮件，检查头
```

然后去 <https://lore.kernel.org/all/> 搜自己的主题，确认列表真的收到了
（有些网络环境下 163 到 vger 会被判垃圾；收不到就换 web 端点或别的邮箱）。

## 2. 每天开始

```sh
cd /home/ubuntu/linux_kernel_git/linux
git fetch origin
git checkout master
git pull --ff-only
git status --short          # 必须干净
```

`linux/` 只跟 `origin`（torvalds/linux）。不要在这个树里放设备提交；
设备内核仍然在 `kernel-ark/liuqin-fedora`。

## 3. 新建一个补丁系列

`b4 prep` 会创建 `b4/<name>` 分支和默认 cover letter。`-f` 指定基线：

```sh
b4 prep -n liuqin-ufs-850 -f v7.4-rc6
```

然后在分支上正常 `git commit`。一个系列只做一件事；通用修复和板级数据
不要混在一个 series。

编辑 cover letter：

```sh
b4 prep --edit-cover
```

自动补 To/Cc（需要网络，会查 MAINTAINERS 和历史收件人）：

```sh
b4 prep -c
```

本地检查（commit message、base、依赖、签名等）：

```sh
b4 prep --check
```

生成 patch 供人工检查：

```sh
b4 prep -p /tmp/liuqin-ufs-850
ls /tmp/liuqin-ufs-850
```

## 4. 发送前

```sh
# 1) 风格检查
./scripts/checkpatch.pl --strict /tmp/liuqin-ufs-850/*.patch

# 2) 收件人
./scripts/get_maintainer.pl /tmp/liuqin-ufs-850/0001-*.patch

# 3) 干跑：只生成邮件，不发送
b4 send --dry-run -o /tmp/liuqin-ufs-850-mail
```

检查 `b4 send` 生成的 `To:`/`Cc:` 和 cover letter。确认后：

```sh
# web 端点
b4 send --use-web-endpoint

# 或本地 SMTP
b4 send
```

发送后，`b4` 会记录 revision。修改后重发：

```sh
b4 prep --edit-cover        # 更新 cover
b4 prep --check
b4 send --dry-run -o /tmp/liuqin-ufs-850-v2-mail
b4 send                     # 自动 v2
```

看 revision / 与上一版的差异：

```sh
b4 prep --show-revision
b4 prep --compare-to v1
```

> `b4 prep --show-info` 在还没有 patch 的空分支上可能报 traceback；先至少
> 有一个 commit 再用。

## 5. 发之前先查：上游有没有人在做

每准备一个系列，先花十分钟查 lore，避免发重复实现：

```sh
# 最直接：浏览器打开，s: 表示只搜主题
#   https://lore.kernel.org/all/?q=s:"关键词"

# 用 b4 取线程来读（-o 目录必须先存在）
export XDG_CACHE_HOME="$PWD/.b4cache"
mkdir -p out/b4survey
b4 mbox -o out/b4survey <message-id>
```

注意：

- `b4 mbox/am -o <dir>` 要求目录已存在，否则报 `FileNotFoundError`；
- 默认缓存是 `~/.cache/b4`，不可写时用 `XDG_CACHE_HOME` 指到工作区；
- `lore` 对没有浏览器特征头的 `curl` 会返回 403，用 `web_fetch`、
  浏览器或 `b4`；
- 搜不到不代表没人做，换关键词（作者常改标题措辞）再试。

我们已经做过的调查和当前结论在 [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md)，
逐条补丁的上游审查归档在
[`archive/UPSTREAM-KERNEL.zh-CN.md`](archive/UPSTREAM-KERNEL.zh-CN.md)。

## 6. 接收和评审别人的系列

```sh
# 下载并应用一个系列（按 cover letter 的 Message-ID）
b4 shazam <msgid>

# 只取 mbox，不应用
b4 am <msgid> -o /tmp/series.mbox

# 对已收系列做 review（本地检查/构建提示）
b4 review <msgid>
```

`b4 shazam` 会尽量找到 base、应用补丁；失败时看它给出的 base 提示，不要
手工猜。

## 7. 处理 review 意见

- 在邮件里回复；保留 `Reviewed-by`/`Acked-by`/`Tested-by` 标签。
- 用 `b4 trailers` 收集/应用标签：

  ```sh
  b4 trailers -u
  ```

- 修改后重发，不要改历史提交的 author；`b4` 会自动生成 v2 的 range-diff。
- 被要求拆补丁时，用 `git rebase -i` 拆，再 `b4 prep --check`；不要用
  squash 把不相关的东西混在一起。

## 8. 合并后

```sh
b4 prep --cleanup b4/liuqin-ufs-850
```

清理前确认补丁已进上游；`cleanup` 会归档分支和 sent 标签。不要提前删，
否则 revision 和 range-diff 记录会丢。

## 9. 分支和提交规则

- 一个 series 一个主题；分支名用 `b4/<topic>`。
- 不 push 到 `linux/` 的 `master`；`master` 只做 upstream 同步。
- commit message：现象 → 根因 → 修法 → 验证；不要写设备名，除非是板级数据。
- `Signed-off-by` 必须由提交者本人 review 后签署；AI 不代签。
- `checkpatch --strict` 必须过。
- 不在本机编译内核；需要编译验证时用 CI 或上游 0-day，把结果写进 cover。
- 上游已有等价提交时用 `git cherry-pick -x <sha>`，不要重写一份。
- 冲突时按上游当前实现重写，不要把 7.3 的形状搬到 7.4。

## 10. 和 GitHub 的关系

`b4` 不依赖 GitHub fork；内核上游主路径是邮件列表。当前 `linux/` 的
`Github` remote 指向 `amil233/linux-liuqin`，fetch refspec 只跟当前测试分支
`liuqin-7.4-test`；它只用于：

- 保存/展示需要公开的测试分支；
- 需要时跑 CI；
- 给不熟悉邮件的人看 patch。

设备日常内核不放在这里；设备内核在 `kernel-ark/liuqin-fedora`。旧的
`liuqin-dev`、`liuqin-sm8475-test`、`dsi-revert-fallback` 和历史草稿分支
已归档到 `archive/2026-12-cleanup/`，不影响 `b4` 工作流。

## 11. 常见问题

| 现象 | 处理 |
|---|---|
| `b4: command not found` | `export PATH="$HOME/.local/bin:$PATH"` |
| `b4 mbox -o <dir>` 报 `FileNotFoundError` | 先 `mkdir -p <dir>` |
| `lore` 返回 403 | 用浏览器/`web_fetch`，或让 `b4` 去取；不要用裸 `curl` |
| 163 发信被拒/被改写 | 确认用授权码、`ssl:465`、`from` 与登录账号一致 |
| `git: 'send-email' is not a git command` | 安装 `git-email`，或用 `b4 send --use-web-endpoint` |
| `b4 prep --show-info` traceback | 空分支先加 commit；或忽略，用 `git log` 看 |
| `b4 send` 找不到 base | `b4 prep -f <tag>` 重新指定，或 `b4 shazam` 的 base 提示 |
| 收件人太多/太少 | `b4 prep -c` 后手工改 cover 的 To/Cc；以 MAINTAINERS 为准 |
| 网络不可用 | `b4 --offline-mode` 做本地检查；发送另找网络 |
