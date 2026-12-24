# 状态（2026-12-24）

Xiaomi Pad 6 Pro（liuqin，128G，天马 `m81_36_02_0a`）当前实机运行
`kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7`。7.4 测试内核虽已修复 UFS PHY
恢复路径（两条自然 DL TCx replay 均能自动恢复），但日常使用又出现系统卡死、
面板突然黑屏、面板花屏、系统无法连接 telnet 等不稳定症状，已决定回到
Fedora `kernel-ark` 的 7.3 LTS 稳定线。

## 当前

| 项 | 状态 |
|---|---|
| 实机内核（当前运行） | `kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7`（待回退） |
| 回退目标内核 | `kernel-ark/liuqin-fedora`：`kernel-7.3.11-0`（Linux 7.3.11 + Fedora 补丁 + 设备提交） |
| 启动与根 | `boot_a`；`userdata` ext4（`LABEL=LIUQIN_ROOT`，`native-root/`） |
| 系统 | Fedora 45 KDE 单系统 |
| 目标日常内核分支 | `kernel-ark/liuqin-fedora`；`linux/liuqin-7.4-test` 暂停，保留为 7.4 测试线 |
| 集成分支 | `xiaomipad-6pro-mainline/liuqin-installer-fedora`；`fedora-rootfs` 从 kernel-ark 取 `liuqin-kernel-<commit>`，现场构建 `kernel-liuqin` RPM 后生成 `boot.7z` / `rootfs.7z` |
| 上游基线 | `linux/master`：Linux 7.4（`87b69755`） |

## 进行中

- **7.3 LTS 回退**：`kernel-ark/liuqin-fedora` 已从 `kernel-7.3.8-0` 重放到
  `kernel-7.3.11-0`（Fedora `fedora-7.3` 当前提交 `183df2aea0f0`）。设备提交
  无冲突重放，原 7.3.8 已包含的两个 GPU GMU 修复被 git rebase 自动丢弃。
  7.3 分支本次不带 `linux/liuqin-7.4-test` 上的两个 UFS PHY 恢复修复：证据还
  不足以确认它们在 7.3 上不会引入其它行为变化，暂缓重放。
- 集成仓已改为消费 kernel-ark 产物并在 Fedora 容器内现场构建 `kernel-liuqin`
  RPM。等待 `liuqin.yml` CI 产出和实机回退验证；验证前设备仍是 7.4 内核。

## 已实机验证（7.4 测试线，暂停）

- `kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7` 已实际命中两次自然 DL TCx
  replay 并自动恢复；但这只修复了恢复路径，不能消除 7.4 日常使用中的其它
  不稳定症状。
- 事故记录见 [`UFS-LINK-INCIDENT.zh-CN.md`](UFS-LINK-INCIDENT.zh-CN.md)。

## 历史改动

- 7.4 内核基座、设备树与启动、显示与音频、集成功能、视频 Iris 等改动见
  [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) 与文档历史；当前暂停 7.4 日常化，
  回到 7.3 LTS 稳定线。

## 文档

| 文档 | 内容 |
|---|---|
| [`STATUS.zh-CN.md`](STATUS.zh-CN.md) | 当前状态 |
| [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md) | 优先级与迁移记录 |
| [`BUILD.zh-CN.md`](BUILD.zh-CN.md) | 构建链与产物 |
| [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) | 刷机、更新、回滚 |
| [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md) | initramfs 救援 |
| [`UFS-LINK-INCIDENT.zh-CN.md`](UFS-LINK-INCIDENT.zh-CN.md) | UFS 链路错误与 PHY 恢复失败事故记录 |
| [`KERNEL-WORKFLOW.zh-CN.md`](KERNEL-WORKFLOW.zh-CN.md) | b4 / git 上游流程 |
| [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) | 上游化状态与计划 |