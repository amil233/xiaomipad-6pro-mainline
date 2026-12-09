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
| [`FEDORA.zh-CN.md`](FEDORA.zh-CN.md) | 为什么换 Fedora、分支划分、传感器映射 |
| [`BUILD.zh-CN.md`](BUILD.zh-CN.md) | 从 ISO 到可刷产物 |
| [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) | 刷机、更新、回滚 |
| [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md) | initramfs 救援 shell |
| [`AUDIT-fedora.zh-CN.md`](AUDIT-fedora.zh-CN.md) | 逐文件依据 |
| [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) | 面板 / 传感器 / 音频驱动的上游化细节 |
| [`UPSTREAM-KERNEL.zh-CN.md`](UPSTREAM-KERNEL.zh-CN.md) | 全部 liuqin 内核改动的上游状态、批次和提交规则 |
| [`UPSTREAM-USERSPACE.zh-CN.md`](UPSTREAM-USERSPACE.zh-CN.md) | UCM / 传感器用户态 / 拓扑 / 固件 / Fedora 打包的上游化方案 |
| [`UPSTREAM-SURVEY.zh-CN.md`](UPSTREAM-SURVEY.zh-CN.md) | 邮件列表现状调查：哪些已合入、哪些别人在途、哪些可以发 |
| [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md) | 当前优先级、三项迁移、工作区整理 |
| [`KERNEL-WORKFLOW.zh-CN.md`](KERNEL-WORKFLOW.zh-CN.md) | git + b4 内核工作流 |
| [`archive/`](archive/) | 历史记录，不再维护 |
