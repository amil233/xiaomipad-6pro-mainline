# 状态（2026-12-21）

Xiaomi Pad 6 Pro（liuqin，128G，天马 `m81_36_02_0a`）当前实机仍运行 Fedora 45
KDE Plasma Mobile + kernel-ark 7.3.8 单系统：从 `boot_a` 启动，根在 `userdata`
的 ext4（`LABEL=LIUQIN_ROOT`，`native-root/`）。工作区已切到新方案，等待 CI 和
一次整机刷机验证：主线 `linux/liuqin-7.4-test` 内核 + Fedora 45 KDE Plasma
Desktop Edition，集成仓改取 linux-liuqin 产物。

## 当前

| 项 | 状态 |
|---|---|
| 实机（未刷新镜像） | Fedora 45 KDE Plasma Mobile，单系统，A 槽启动；kernel-ark 7.3.8 |
| 目标内核 | `linux/liuqin-7.4-test`：主线 `v7.4`（`87b69755`，2026-12-20）+ 有序设备补丁；kernel-ark 仅作回退/参考 |
| 目标用户态 | Fedora 45 KDE Plasma Desktop Edition（ISO 在 `releases/45/KDE/aarch64/iso`） |
| 整机镜像 | `xiaomipad-6pro-mainline/liuqin-installer-fedora`；`fedora-rootfs` 取 linux-liuqin 的 `liuqin-kernel-<commit>` artifact，安装其中的 kernel RPM |
| 上游主线 | `linux/master` 同步 `torvalds/linux`（`87b69755`，Linux 7.4，2026-12-20）；`linux/liuqin-sm8475` 为板级草稿 |

已验证（实机，旧 kernel-ark + KDE Mobile 组合）：启动、显示、触控、音频、传感器
（加速度计、环境光、自动旋转）、Wi-Fi、`dnf`、`liuqin-provision`、`resize2fs`、
首次设置。

## 进行中

- **主线内核 + Fedora 用户态**：`liuqin-7.4-test` 已重放到 `v7.4`（`87b69755`），配置
  改为 Fedora 生产配置（SELinux、模块化显示链、TEE/QSEECOM），CI 上传
  `liuqin-kernel-<commit>` artifact（含 `kernel-rpm/`）。尚未结合用户态在真机验证。
- **KDE Edition rootfs**：ISO、校验和与包检查已切到 KDE Plasma Desktop Edition；
  等待 CI 构建和一次刷机确认首次设置、登录和桌面。
- **ABL 根 compatible**：ABL 运行时交给内核的根 compatible 是原厂
  `qcom,cape-mtp`/`qcom,cape`/`qcom,mtp`；主线上这条路径仍需保留
  `qcom,cape` 的 UBWC/PD/cpufreq 表项，集成仓 boot 装配合并 stock/mainline
  根 compatible。主线干净板级 `xiaomi,liuqin` 仍不能直接走这条 ABL 路径。
- **测试树待重做项**：`sound/soc/qcom/sc8280xp.c` 和
  `drivers/gpu/drm/panel/panel-novatek-nt36532.c` 仍需按主线最新框架收敛后，
  才能拆出上游 commit。
- **三项迁移**：音频调音（UCM 817/18/DRE/噪声门 + LibraryConfig + 四声道
  配置）与待机（boot DTB 5 项修正 + suspend-log）已迁入集成仓，待刷机验证；
  视频硬编/硬解（Iris2 CP_NON_PIXEL 方案）待落到主线基座。
  见 [`ROADMAP.zh-CN.md`](ROADMAP.zh-CN.md)。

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
