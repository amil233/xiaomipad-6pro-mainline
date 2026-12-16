# 产物怎么来

内核在 `kernel-ark` 的 GitHub Actions 上编译；整机镜像在
`xiaomipad-6pro-mainline` 的 `fedora-rootfs` 工作流上装配。设备构建只使用
`kernel-ark/liuqin-fedora` 的产物；`linux/` 只做上游。

## 1. 产物

| artifact | 内容 |
|---|---|
| `boot.7z` | boot.img（内核 Image + 设备树 + initramfs + ABL overlay）和本次构建的 `kernel-liuqin-*.aarch64.rpm` |
| `rootfs.7z` | `rootfs.simg`（Android sparse 格式的 ext4 根） |
| `liuqin-files-<sha>` | `liuqin-device`、`liuqin-sensors` 两个 RPM、`SHA256SUMS`、`fedora-report.txt`、清单和身份文件 |

boot.img 内的内核版本与根里的 `kernel.release` 必须匹配；RPM 用于更新根里的
模块和 release 标记。

## 2. 内核 CI

推送 `kernel-ark/liuqin-fedora` 触发 `.github/workflows/liuqin.yml`，产物
`liuqin-kernel-<commit>/` 包含：

- `kernel/`：Image、dtb、`.config`、`build-info.json`；
- `kernel-modules/`：`modules.tar`、`kernel.release`、`modules.manifest`。

设备配置和模块裁剪在内核仓的
`redhat/configs/custom-overrides/generic/arm/aarch64/`，由 `build_configs.sh`
按 Fedora 的配置层合并；集成仓只取产物。

## 3. 镜像 CI（`fedora-rootfs`）

推送到 `xiaomipad-6pro-mainline/liuqin-installer-fedora` 且改动了
`tools/`、`initramfs/init`、`device/audio-topology/**`、`kernel/source.json`
或工作流时触发：

1. 从 `dl.fedoraproject.org` 下载 Fedora 45 KDE Mobile Live ISO，按官方校验值核对；
2. 解出 `LiveOS/squashfs.img` 内的根文件系统，保留属主、ACL 和 SELinux 标签；
3. 下载 kernel-ark 最新成功的内核产物，在 `fedora:45` 容器中打成
   `kernel-liuqin` RPM 并装入树；移除 Fedora 自带内核和 `/boot` 内容；
4. 整理树：写 `/etc/liuqin-native-root`、清 `machine-id`、SELinux 设
   permissive，生成 `native-root.hashes`；
5. 编扬声器拓扑，用内核产物 + ABL overlay + 新 initramfs 组装 boot.img；
6. 树放进 `native-root/`，生成卷标 `LIUQIN_ROOT` 的 ext4 镜像，并通过
   `e2fsck`/卷标/`debugfs` 检查；
7. 生成 `boot.7z` 和 `rootfs.7z`，第三个 artifact 保存 RPM、校验和与报告。

装配后还会在 CI 跑离线校验：`tools/verify-tree-runtime.py` 检查 ELF 依赖链，
以及启动链的单元、udev、D-Bus、策略和服务。任一失败不出镜像。

运行环境：`ubuntu-26.04-arm`（arm64）；RPM 步骤在 `fedora:45` 容器内执行，
`tools/fedora-container.sh` 固定 `--platform linux/arm64` 并核对架构。

## 4. 刷机与只换内核

刷机命令见 [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md)。只换内核时：

1. 用新的内核产物重新装配 boot.img（同一次 `fedora-rootfs` 或本地
   `tools/build-liuqin-fedora-boot.sh`）；
2. 在平板上安装新的 `kernel-liuqin-*.aarch64.rpm`；
3. 刷 `boot_a`。

rootfs 只在内核版本标记之外的内容变化时才需要重刷；常规换内核不动 rootfs。

## 5. 输入来源

| 输入 | 来源 |
|---|---|
| 内核产物 | `kernel-ark/liuqin-fedora` 的 CI |
| Fedora Live ISO | `dl.fedoraproject.org` + 官方 `CHECKSUM` |
| 固件、WLAN tuple、ABL 分析 | `device/firmware-pool`、`device/wlan-tuple`、`device/abl-analysis` |
| 音频拓扑源码 | `device/audio-topology/upstream` |
