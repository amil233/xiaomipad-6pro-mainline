# 状态（2026-12-07）

Fedora 45 KDE Plasma Mobile 单系统，设备已达到日常可用。

## 当前

- 内核：kernel-ark `liuqin-fedora`，基座 `fedora-7.3`（7.3.8 + Fedora 补丁），
  liuqin 设备提交在 `liuqin-migration.md`。
- 根：`userdata` 的 ext4（`LABEL=LIUQIN_ROOT`，根在 `native-root/`），从 `boot_a`
  直接启动，没有 Android。
- 已验证：启动、显示、触控、音频、传感器（加速度计、环境光、自动旋转）、Wi-Fi、
  `dnf`、`liuqin-provision`、`resize2fs`、首次设置。
- 维护：内核走 kernel-ark CI；整机走 `fedora-rootfs`，出 `boot.7z` / `rootfs.7z`。

## 非目标

电源键、指纹、SELinux 收紧。它们不影响当前可用性，不作为测试或发布门槛。
相机不在此列：它按 [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md) 排在最后，单独验收。

## 文档

| 文档 | 内容 |
|---|---|
| [`BUILD.zh-CN.md`](BUILD.zh-CN.md) | 从 ISO 到可刷产物 |
| [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) | 刷机、更新、回滚 |
| [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md) | initramfs 救援 shell |
| [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) | 面板 / 传感器 / 音频驱动的上游化细节 |
| [`UPSTREAM-KERNEL.zh-CN.md`](UPSTREAM-KERNEL.zh-CN.md) | 逐条补丁的上游审查：可发、需系列、不发 |
| [`BOARD-SERIES.zh-CN.md`](BOARD-SERIES.zh-CN.md) | liuqin 同名变体、面板/触摸固件与 DTS 拆分 |
| [`SM8475-PREREQ.zh-CN.md`](SM8475-PREREQ.zh-CN.md) | SM8475 SoC 前置审计：哪些复用、哪些在途、哪些要写 |
| [`LIUQIN-UPSTREAM-PLAN.zh-CN.md`](LIUQIN-UPSTREAM-PLAN.zh-CN.md) | liuqin 上游化分阶段提交计划 |
| [`7.4-FULL-PORT.zh-CN.md`](7.4-FULL-PORT.zh-CN.md) | 7.3→7.4 全量 forward-port 清单和测试树流程 |
| [`UPSTREAM-COLLAB.zh-CN.md`](UPSTREAM-COLLAB.zh-CN.md) | 其他人在做的 SM8475/小米平板/音频工作与复用决策 |
| [`FULL-PORT-AUDIT.zh-CN.md`](FULL-PORT-AUDIT.zh-CN.md) | 全量 7.4 port 的上游回归审计与测试树例外 |
| [`AI-SKILLS-NOTES.zh-CN.md`](AI-SKILLS-NOTES.zh-CN.md) | Sasha Levin 的 kernel agent skills 与本地合规规则 |
| [`CHANGE-REVIEW.zh-CN.md`](CHANGE-REVIEW.zh-CN.md) | 7.4 测试树逐文件改动、影响和理由 |
| [`MISSING-SUPPORT.zh-CN.md`](MISSING-SUPPORT.zh-CN.md) | 尚未加入的驱动/功能（不含相机/指纹） |
| [`CI-FAILURE-2026-12-12.zh-CN.md`](CI-FAILURE-2026-12-12.zh-CN.md) | 首次 7.4 test CI 失败原因与修复 |
| [`KERNEL-UPDATE.zh-CN.md`](KERNEL-UPDATE.zh-CN.md) | 实机安装新 kernel RPM + 刷 boot.img，不重装 rootfs |
| [`USB-RESCUE-NO-UDC.zh-CN.md`](USB-RESCUE-NO-UDC.zh-CN.md) | stage-1 no UDC / sync_state pending 诊断 |
| [`ABL-DTB-IDENTITY.zh-CN.md`](ABL-DTB-IDENTITY.zh-CN.md) | ABL 根 compatible 与 qcom,cape 表项：已失败的 DTB 装配记录 |
| [`USB-TRANSFER.zh-CN.md`](USB-TRANSFER.zh-CN.md) | stage-1 USB telnet 文件传输（HTTP/nc/tftp） |
| [`INITRAMFS-REVIEW.zh-CN.md`](INITRAMFS-REVIEW.zh-CN.md) | initramfs 逐段用途、潜在问题和修复 |
| [`UPSTREAM-USERSPACE.zh-CN.md`](UPSTREAM-USERSPACE.zh-CN.md) | UCM / 传感器用户态 / 拓扑 / 固件 / Fedora 打包的上游化方案 |
| [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md) | 当前优先级、三项迁移、工作区整理 |
| [`KERNEL-WORKFLOW.zh-CN.md`](KERNEL-WORKFLOW.zh-CN.md) | git + b4 内核工作流 |
| [`archive/`](archive/) | 历史记录 |
