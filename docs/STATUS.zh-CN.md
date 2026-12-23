# 状态（2026-12-21）

Xiaomi Pad 6 Pro（liuqin，128G，天马 `m81_36_02_0a`）实机已验证内核
`kernel-liuqin-7.4.0-liuqin.g5ebffcabb380`：点亮正常，日常使用正常。设备从
`boot_a` 启动，根位于 `userdata` 的 ext4（`LABEL=LIUQIN_ROOT`，`native-root/`）。

## 当前

| 项 | 状态 |
|---|---|
| 实机内核（已验证） | `kernel-liuqin-7.4.0-liuqin.g5ebffcabb380`（Linux 7.4 + liuqin 设备补丁） |
| 启动与根 | `boot_a`；`userdata` ext4（`LABEL=LIUQIN_ROOT`，`native-root/`） |
| 系统 | Fedora 45 KDE 单系统 |
| 日常内核分支 | `linux/liuqin-7.4-test`：Linux 7.4（`87b69755`）+ 有序设备补丁；内核 CI 产出 `liuqin-kernel-<commit>` artifact 和 `kernel-rpm/` |
| 集成分支 | `xiaomipad-6pro-mainline/liuqin-installer-fedora`；`fedora-rootfs` 消费内核 artifact，生成 `boot.7z` / `rootfs.7z` |
| 上游基线 | `linux/master`：Linux 7.4（`87b69755`） |

## 已实机验证

- `kernel-liuqin-7.4.0-liuqin.g5ebffcabb380` 在实机点亮并正常使用。

## 已落地改动

- **7.4 内核基座**：`liuqin-7.4-test` 基于 Linux 7.4（`87b69755`）重放，采用
  Fedora 生产配置（SELinux、模块化显示链、TEE/QSEECOM）；CI 生成内核 artifact 和
  `kernel-liuqin` RPM。
- **设备树与启动**：SM8475 SoC 支持、liuqin 板级 DTS；集成仓 boot 装配合并
  stock/mainline 根 compatible，内核保留 `qcom,cape` 的 UBWC/PD/cpufreq 表项。
- **显示与音频**：`sc8280xp.c` 的 liuqin TDM 策略按 7.4 主线框架收敛；NT36532
  天马面板和 DSI bonded PLL 时序按 7.4 主线框架接入。
- **集成功能**：`liuqin-init` 合并首次启动扩根与 persist 导入；WCD938x 平台
  codec 进入开机自动加载；音频调音和待机配置已迁入。
- **视频**：SM8450 Iris 平台数据已接入 7.4 主线 iris 框架。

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
