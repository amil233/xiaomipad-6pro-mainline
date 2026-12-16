# xiaomipad-6pro-mainline（liuqin-installer-fedora）

Xiaomi Pad 6 Pro（liuqin，128G）上的 Fedora 45 KDE Plasma Mobile 单系统：
使用 kernel-ark `liuqin-fedora` 的内核，A 槽启动。

分区保持原厂：`boot_a` 装 boot.img；`userdata` 是唯一数据分区（根和 `/home`
都在这块 ext4 上，卷标 `LIUQIN_ROOT`，根在 `native-root/` 下），没有单独的
`/boot` 分区。

## 产物

```text
kernel-ark/liuqin-fedora ──CI──> 内核产物
                                   │
                                   ▼
本仓库 fedora-rootfs 工作流
  1. 下载 Fedora Live ISO，核对官方校验，解出根
  2. 用内核产物生成 kernel-liuqin RPM 并装入树
  3. 整理树并装配 boot.img
  4. 生成 ext4 根镜像 → boot.7z / rootfs.7z
                                   │
                                   ▼
fastboot flash boot_a boot.img
fastboot flash userdata rootfs.simg
```

设备镜像只使用 kernel-ark 的内核产物。boot.img 钉着构建时的内核版本号，
启动时与根里的 `/usr/share/liuqin/kernel.release` 比对，不一致进入 initramfs
救援 shell；boot.img 与 rootfs 必须来自同一次构建。

## 命令

```sh
sha256sum -c SHA256SUMS      # SHA256SUMS 在 liuqin-files-<sha> 里
7z x boot.7z
7z x rootfs.7z
fastboot flash boot_a   boot.img
fastboot flash userdata rootfs.simg
```

## 文档

- [`STATUS`](docs/STATUS.zh-CN.md)：当前状态
- [`BUILD`](docs/BUILD.zh-CN.md)：产物与构建链
- [`INSTALL`](docs/INSTALL.zh-CN.md)：刷机、更新、回滚
- [`RESCUE`](docs/RESCUE.zh-CN.md)：initramfs 救援
- [`UPSTREAM`](docs/UPSTREAM.zh-CN.md)：上游化状态
