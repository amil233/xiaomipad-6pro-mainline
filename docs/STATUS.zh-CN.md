# 状态（2026-12-16）

Xiaomi Pad 6 Pro（liuqin，128G，天马 `m81_36_02_0a`）运行 Fedora 45 KDE
Plasma Mobile 单系统，从 `boot_a` 启动，根在 `userdata` 的 ext4
（`LABEL=LIUQIN_ROOT`，`native-root/`）。设备日常可用。

## 当前

| 项 | 状态 |
|---|---|
| 设备 | Fedora 45 KDE Plasma Mobile，单系统，A 槽启动 |
| 设备内核 | `kernel-ark/liuqin-fedora`，基于 `fedora-7.3` / `kernel-7.3.8-0`（7.3.8 + Fedora 补丁 + 设备提交） |
| 整机镜像 | `xiaomipad-6pro-mainline/liuqin-installer-fedora`；`fedora-rootfs` 工作流取 kernel-ark 最新成功产物 |
| 上游主线 | `linux/master` 同步 `torvalds/linux`（`d74658b96e25`，2026-12-15）；`linux/liuqin-sm8475` 为板级草稿；`linux/liuqin-7.4-test` 为 7.4 测试树 |
| 参考 | `liuqin-fedora/main`（只读）；`fedora-kernel-src/f45` |

已验证（实机）：启动、显示、触控、音频、传感器（加速度计、环境光、自动旋转）、
Wi-Fi、`dnf`、`liuqin-provision`、`resize2fs`、首次设置。

## 进行中

- **7.4 测试树**（`linux/liuqin-7.4-test`）：全量 forward-port 设备代码，
  等待 CI 编译和真机验证。测试配置需 `SM_DISPCC_8450=y`、`DRM_SIMPLEDRM=y`；
  bonded dual-DSI PLL 已在测试树中处理。
- **ABL 根 compatible**：ABL 运行时交给内核的根 compatible 是原厂
  `qcom,cape-mtp`/`qcom,cape`/`qcom,mtp`；测试树必须保留 `qcom,cape` 的
  UBWC/PD/cpufreq 表项，否则 `msm_mdss` probe 失败。主线板级
  `xiaomi,liuqin` 在这条 ABL 路径上无法直接启动，这是当前上游化的阻塞。
- **测试树待重做项**：`sound/soc/qcom/sc8280xp.c` 和
  `drivers/gpu/drm/panel/panel-novatek-nt36532.c` 需从 7.4 主线重写后，才能
  拆出上游 commit。
- **三项迁移**：音频调音 → 待机 → 视频硬编/硬解，见
  [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md)。相机是 backlog。

## 文档

| 文档 | 内容 |
|---|---|
| [`STATUS.zh-CN.md`](STATUS.zh-CN.md) | 当前状态 |
| [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md) | 优先级与三项迁移 |
| [`BUILD.zh-CN.md`](BUILD.zh-CN.md) | 构建链与产物 |
| [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) | 刷机、更新、回滚 |
| [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md) | initramfs 救援 |
| [`KERNEL-WORKFLOW.zh-CN.md`](KERNEL-WORKFLOW.zh-CN.md) | b4 / git 上游流程 |
| [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) | 上游化状态与下一步 |
