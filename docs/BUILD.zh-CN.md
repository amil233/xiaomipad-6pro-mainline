# 产物怎么来

内核在各自的仓库由 GitHub Actions 编译；整机镜像在
`xiaomipad-6pro-mainline` 的 `fedora-rootfs` 工作流上装配。`kernel/source.json`
列出两个来源并指定当前默认：Fedora 稳定线 `kernel-ark/liuqin-fedora`，以及
主线测试线 `linux-liuqin/liuqin-7.4-test`。集成仓取当前来源最新成功构建的
内核 artifact，再在 Fedora 容器中现场构建 `kernel-liuqin` RPM。两条线的产物
结构相同，装配方式也一样。
当前实机仍运行 7.4 测试内核 `kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7`，
7.3 回退产物待构建和验证。

改 `kernel/source.json` 的 `default` 就是切换来源：推送后两个 Fedora 工作流
都从新来源取产物。手动运行入口受默认分支限制，不在这里提供；选择由配置
决定。下载后的产物放在 `ci/<来源>/liuqin-kernel-<commit>/`，同一次运行的
rootfs 和 boot.img 始终使用这一目录。

## 1. 产物

| artifact | 内容 |
|---|---|
| `boot.7z` | boot.img（内核 Image + 设备树 + initramfs + ABL overlay）和本次构建的 `kernel-liuqin-*.aarch64.rpm` |
| `rootfs.7z` | `rootfs.simg`（Android sparse 格式的 ext4 根） |
| `liuqin-files-<sha>` | `liuqin-device`、`liuqin-sensors` 两个 RPM、`SHA256SUMS`、`fedora-report.txt`、内核 `build-info.json`、清单和身份文件 |

boot.img 内的内核版本与根里的 `kernel.release` 必须匹配；RPM 由集成仓根据
当前来源的产物现场构建，用于更新根里的模块和 release 标记。

## 2. 内核 CI

推送内核仓库对应的分支，触发该仓库的内核工作流，产物
`liuqin-kernel-<commit>/`。两条线的公共结构是：

- `kernel/`：Image、dtb、`.config`、vmlinux、System.map、`build-info.json`、
  `SHA256SUMS`；
- `kernel-modules/`：`modules.tar`、`modules.manifest`、`kernel.release`、
  `kernel.commit`、`SHA256SUMS`。

目前 `kernel-ark` 是 `liuqin-fedora`（Fedora `fedora-7.3` 快照 + 设备提交）
运行 `liuqin.yml`，`linux-liuqin` 是 `liuqin-7.4-test` 运行
`liuqin-kernel.yml`。主线产物另有 `kernel-rpm/`，本装配流程不使用它。
kernel-ark 的设备配置在
`redhat/configs/custom-overrides/generic/arm/aarch64/` 与
`redhat/configs/liuqin-trim.*` 中维护，由集成仓根据产物现场打包。

## 3. 镜像 CI（`fedora-rootfs`）

推送到 `xiaomipad-6pro-mainline/liuqin-installer-fedora` 且改动了
`tools/`、`initramfs/init`、`device/audio-topology/**`、`kernel/source.json`
或工作流时触发：

1. 从 `dl.fedoraproject.org` 下载 Fedora 45 KDE Plasma Desktop Edition 的 Live ISO，
   按官方校验值核对；
2. 解出 `LiveOS/squashfs.img` 内的根文件系统，保留属主、ACL 和 SELinux 标签；
3. 从 `kernel/source.json` 当前来源取最新成功 run 的
   `liuqin-kernel-<commit>` artifact，在 Fedora 容器里用
   `tools/build-liuqin-kernel-rpm.sh build` 从 `kernel-modules/` 现场构建
   `kernel-liuqin` RPM 并装入树；移除 Fedora 自带内核和 `/boot` 内容；
4. 整理树：写 `/etc/liuqin-native-root`、清 `machine-id`、SELinux 设
   permissive，生成 `native-root.hashes`；
5. 编扬声器拓扑，用 kernel artifact 的 Image/dtb + ABL overlay + 新 initramfs
   组装 boot.img；
6. 树放进 `native-root/`，生成卷标 `LIUQIN_ROOT` 的 ext4 镜像，并通过
   `e2fsck`/卷标/`debugfs` 检查；
7. 生成 `boot.7z` 和 `rootfs.7z`，第三个 artifact 保存 RPM、校验和与报告。

装配后会在 CI 跑离线校验：`tools/verify-tree-runtime.py` 检查 ELF 依赖链，
以及启动链的单元、udev、D-Bus、策略和服务。离线校验通过后生成镜像。

运行环境：`ubuntu-26.04-arm`（arm64）；RPM 步骤在 `fedora:45` 容器内执行，
`tools/fedora-container.sh` 固定 `--platform linux/arm64` 并核对架构。

## 4. 刷机与只换内核

刷机命令见 [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md)。只换内核时：

1. 用新的内核 artifact 重新装配 boot.img（同一次 `fedora-rootfs` 或本地
   `tools/build-liuqin-fedora-boot.sh`）；
2. 在平板上安装同一次构建的 `kernel-liuqin-*.aarch64.rpm`；
3. 刷 `boot_a`。

rootfs 保留原有内容；常规内核更新通过更新 boot.img 和内核 RPM 完成。用户态
内容变化时，重新生成并刷入 rootfs。切换内核来源同样走这条路径：装该次构建
的 RPM、刷该次的 boot.img，rootfs 无需因来源不同而重刷。

## 5. 输入来源

| 输入 | 来源 |
|---|---|
| 内核与内核包 | `kernel/source.json` 当前来源的内核 CI；RPM 由集成仓现场构建 |
| Fedora Live ISO | `dl.fedoraproject.org`（KDE Edition）+ 官方 `CHECKSUM` |
| 固件、WLAN tuple、ABL 分析 | `device/firmware-pool`、`device/wlan-tuple`、`device/abl-analysis` |
| 音频拓扑源码 | `device/audio-topology/upstream` |
