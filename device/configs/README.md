# device/configs —— 已删除的 Ubuntu 线配置片段

这里原来放的是 Ubuntu/GNOME 线的内核配置碎片（firstboot、snap、AppArmor、
Waydroid、桌面兼容、传感器、键盘、相机、指纹和模块裁剪），由集成仓的
`.github/actions/kernel` 在构建内核时追加到内核配置里。

Fedora 线不再这样配置内核：内核由 kernel-ark 的 `fedora-7.3` 线构建，所有设备
选项和模块裁剪都以 Fedora 配置层的文件形式放在内核仓
`redhat/configs/custom-overrides/generic/arm/aarch64/`，由 `build_configs.sh`
按 `common → fedora → pending-fedora → custom-overrides` 一次合并。Fedora 基础
配置已经带 SELinux、PSI、nftables 等，Ubuntu 碎片里的这些项不需要了；Ubuntu
线的 snap、AppArmor、Waydroid 选项也不应该在 Fedora 内核里出现。

文件本身可以从 git 历史取出：

    git log --diff-filter=D -- device/configs
    git show <commit>^:device/configs/liuqin-firstboot.config

Ubuntu 线仍然在 `liuqin-install` 分支上使用它们；这个分支不再需要。
