# 状态（2026-12-16）

Xiaomi Pad 6 Pro（liuqin，128G，天马 `m81_36_02_0a`）运行 Fedora 45 KDE
Plasma Mobile 单系统，从 A 槽（`boot_a`）启动，根在 `userdata` 的 ext4
（`LABEL=LIUQIN_ROOT`，`native-root/`）。设备已达到日常可用。

## 当前基线

| 项 | 状态 |
|---|---|
| 设备 | Fedora 45 KDE Plasma Mobile，单系统，无 Android；根 `userdata` ext4，A 槽启动 |
| 设备内核 | `kernel-ark/liuqin-fedora`，基座 `fedora-7.3` / tag `kernel-7.3.8-0`（7.3.8 + Fedora 补丁 + 设备提交）；本地最新 `134e6c148fe1`（文档迁出，待推送） |
| 整机集成 | `xiaomipad-6pro-mainline/liuqin-installer-fedora`（基线 `845f7f6`，本次文档整理提交待推送）；`fedora-rootfs` 工作流取 kernel-ark 最新成功产物组装 `boot.7z` / `rootfs.7z` |
| 上游主线 | `linux/master` 同步 `torvalds/linux`（`d74658b96e25`，2026-12-15）；`liuqin-sm8475` 3 个 commit 草稿；`liuqin-7.4-test` 7.4 全量 port 测试树 |
| 参考 | `liuqin-fedora/main`（psych2090707 的 Remix v0.2.0-beta.1，只读）；`fedora-kernel-src/f45` 已同步最新 |
| 清理归档 | `archive/2026-12-cleanup/`：已删除分支的 git bundle 和 ref 清单 |

已验证（此前实机）：启动、显示、触控、音频、传感器（加速度计、环境光、自动旋转）、
Wi-Fi、`dnf`、`liuqin-provision`、`resize2fs`、首次设置。日常设备仍使用
kernel-ark 7.3.8 基线，7.4 测试树不进入日常镜像。

## 当前在做与阻塞

- **7.4 测试树**（`linux/liuqin-7.4-test`）：全量 forward-port，已导入设备
  代码，待 CI 编译和真机验证。已处理 bonded DSI PLL 和测试配置
  （`SM_DISPCC_8450=y`、`DRM_SIMPLEDRM=y`）；细节见
  [`archive/DISPLAY-BONDED-PLL.zh-CN.md`](archive/DISPLAY-BONDED-PLL.zh-CN.md)。
- **ABL 根 compatible 限制**：ABL 实际交给内核的根 compatible 是原厂
  `qcom,cape-mtp`/`qcom,cape`/`qcom,mtp`，不会采用主线板级
  `xiaomi,liuqin`。测试树必须保留 UBWC/PD/cpufreq 的 `qcom,cape` 表项；
  在找到不依赖根 compatible 的路径前，不能按“删表项 + 换 boot DTB”验证。
  见 [`archive/ABL-DTB-IDENTITY.zh-CN.md`](archive/ABL-DTB-IDENTITY.zh-CN.md)。
- **测试树例外**：`sound/soc/qcom/sc8280xp.c` 和
  `drivers/gpu/drm/panel/panel-novatek-nt36532.c` 仍是设备 fork 形态，拆上游
  commit 前必须从 7.4 主线重做。
- **三项迁移**：音频调音 → 待机 → 视频硬编/硬解仍按
  [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md) 推进；相机是 backlog，不排期。
- **上游化**：当前分支、补丁判断和下一步见
  [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md)。

## 文档

| 文档 | 内容 |
|---|---|
| [`STATUS.zh-CN.md`](STATUS.zh-CN.md) | 当前状态（本文） |
| [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md) | 优先级、三项迁移、验收 |
| [`BUILD.zh-CN.md`](BUILD.zh-CN.md) | 内核 CI 和整机镜像构建链 |
| [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) | 刷机、只更新内核、回滚、启动检查 |
| [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md) | initramfs 救援 shell 和 USB 通道 |
| [`KERNEL-WORKFLOW.zh-CN.md`](KERNEL-WORKFLOW.zh-CN.md) | git / b4 上游流程 |
| [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) | 上游化状态、补丁判断和下一步 |
| [`archive/README.md`](archive/README.md) | 带日期分析和专项审查归档（不再维护） |
