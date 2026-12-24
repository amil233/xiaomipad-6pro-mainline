# 内核工作流（git + b4）

面向 `linux/` 的上游补丁准备；push、发信由用户执行。上游基线见
[`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md)。

## 1. 环境

```sh
export PATH="$HOME/.local/bin:$PATH"   # b4 在 ~/.local/bin/b4
git config user.name
git config user.email
```

邮箱配置（以 163 SMTP 为例，只在 `linux/` 仓库生效）：

```sh
git config sendemail.smtpServer      smtp.163.com
git config sendemail.smtpServerPort  465
git config sendemail.smtpEncryption  ssl
git config sendemail.smtpUser        you@163.com
git config sendemail.from            "Your Real Name <you@163.com>"
git config sendemail.confirm         auto
```

授权码交给 credential helper，或放入权限 600 的 `~/.authinfo`。第一次发送先自测：

```sh
b4 send --reflect
b4 send --dry-run -o /tmp/mailcheck
```

## 2. 每日同步

```sh
cd /home/ubuntu/linux_kernel_git/linux
git fetch origin
git checkout master
git pull --ff-only
git status --short
```

## 3. 新建并准备系列

```sh
b4 prep -n liuqin-<topic> -f <base-tag>   # 例如 v7.4-rc6，按 git tag 选
git commit                                 # 一个系列聚焦一个主题
b4 prep --edit-cover                       # 写 cover letter
b4 prep -c                                 # 按 MAINTAINERS 补 To/Cc
b4 prep --check                            # 本地检查
b4 prep -p /tmp/liuqin-<topic>             # 生成 patch
```

发送前检查：

```sh
./scripts/checkpatch.pl --strict /tmp/liuqin-<topic>/*.patch
./scripts/get_maintainer.pl /tmp/liuqin-<topic>/0001-*.patch
b4 send --dry-run -o /tmp/liuqin-<topic>-mail
```

先查 lore 是否已有同类实现：

```sh
# https://lore.kernel.org/all/?q=s:"关键词"
mkdir -p out/b4survey
XDG_CACHE_HOME="$PWD/.b4cache" b4 mbox -o out/b4survey <message-id>
```

用户确认后发送：

```sh
b4 send --use-web-endpoint     # 或 b4 send 走本地 SMTP
```

## 4. 评审、重发与收尾

```sh
b4 trailers -u                 # 收集 Reviewed-by / Acked-by / Tested-by
b4 prep --edit-cover           # 更新 cover
b4 prep --check
b4 send --dry-run -o /tmp/liuqin-<topic>-v2-mail
b4 send                        # 自动生成下一版
b4 prep --show-revision
b4 prep --compare-to v1
b4 prep --cleanup b4/liuqin-<topic>   # 确认合入后归档分支
```

## 5. 提交规则

- 一个系列聚焦一个主题；分支用 `b4/<topic>`；`master` 用于 upstream 同步。
- commit message 按现象 → 根因 → 修法 → 验证记录；板级数据 commit 标注设备名。
- `Signed-off-by` 由提交者本人在 review 后签署；AI 辅助内容和验证范围在
  cover letter 中如实披露。
- `checkpatch --strict` 通过；编译验证在 CI 或上游 0-day 完成，结果写入 cover。
- 上游已有等价提交时用 `git cherry-pick -x <sha>`；冲突按上游当前实现重写。
- 当前设备日常内核在 `kernel-ark/liuqin-fedora`（7.3 LTS）；`linux/liuqin-7.4-test`
  暂停，保留为 7.4 测试线。
- 上游仓库为 `torvalds/linux`；`Github` remote 用于保存和展示测试分支及 CI。

## 6. 常见问题

| 现象 | 处理 |
|---|---|
| `b4: command not found` | `export PATH="$HOME/.local/bin:$PATH"` |
| `b4 mbox -o <dir>` 报 `FileNotFoundError` | 先 `mkdir -p <dir>` |
| lore 返回 403 | 用 `b4` 或浏览器获取，避开裸 `curl` |
| `git: 'send-email' is not a git command` | 用 `b4 send` |
| `b4 send` 的 base 查询 | `b4 prep -f <tag>` 重新指定 |
| 离线环境 | `b4 --offline-mode` 做本地检查 |
