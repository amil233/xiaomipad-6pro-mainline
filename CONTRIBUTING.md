# 参与贡献

本仓库只维护 **Xiaomi Pad 6 Pro（liuqin，128G）的运行 Fedora 45**，工作分支是
**`liuqin-installer-fedora`**。`main` 只保留 2026 年从参考项目 v0.6.0 分出来时的
历史骨架，不再接受更新；Ubuntu + GNOME 线在 `liuqin-install`，不要混用。

## 范围

- 内核改动在内核仓 **`kernel-ark` 的 `liuqin-fedora` 分支**（从官方
  `fedora-7.3` 快照而来，7.3.6 + Fedora 补丁 + 设备提交）；本仓库只放
  设备配置、用户态适配、构建/安装工具、initramfs 与文档。
- **不要提交 Android/双系统相关内容**：Android 资产、KernelSU 回切模块、
  `liuqin-switch` 已移除；参考项目式的安装器（`installer.img` / `install.py` /
  `--layout dual`）已整体移除，不再实现设备端安装流程。上机只保留两条 fastboot：
  `boot.img → boot_a`、`rootfs.simg → userdata`（原厂单块数据分区）；rootfs
  镜像由 `fedora-rootfs` 工作流或 `tools/build-liuqin-fedora-image.sh` 从整理好的
  Fedora 根目录树生成。
- ROM 输入只用 `V14.0.9.0.TMYCNXM`；不要引入 `OS2.0.6.0` 的数值或固件。
- 文档只维护中文；英文版在 `main` 的历史骨架里，不再更新。

## 提交

- 先验证再改：提交信息写清内核/镜像版本、依据、影响范围。
- 一个提交只做一件事；内核升级按"改 kernel-ark → CI 绿 → 出 boot/rootfs →
  上机点亮 → 才进下一批"。
- 本地提交即可，**不要 push**；把提交号和推送命令交给维护者。
- 文档改动同步更新 `docs/STATUS.zh-CN.md`（唯一状态源），历史文档只进
  `docs/archive/`。

## 不要做的事

- 不在开发机上编译内核或整机镜像；构建只走 GitHub Actions。
- 不把 `device/firmware`、`device/firmware-pool`、`device/wlan-tuple`、
  `device/sensors/rom`、`device/audio-topology/upstream`、`device/abl-analysis`
  整目录替换成别的来源。
