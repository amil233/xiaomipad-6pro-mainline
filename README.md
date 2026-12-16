# xiaomipad-6pro-mainline（liuqin-installer-fedora 分支）

Xiaomi Pad 6 Pro（liuqin，128G）上的 Fedora 45 KDE Plasma Mobile 单系统：使用
kernel-ark `liuqin-fedora` 构建的设备内核，A 槽启动，没有 Android。

分区保持原厂：`boot_a` 装 boot.img，`userdata` 是唯一的数据分区（根和 `/home`
都在这块 ext4 上，卷标 `LIUQIN_ROOT`，树在 `native-root/` 下），没有单独的
`/boot` 分区。

本仓库只保留 `liuqin-installer-fedora` 分支，只服务 Fedora 路线；旧的
`main`、`liuqin-install`（Ubuntu + GNOME）和第三方 `liuqin-6.17test` 分支已
归档到工作区 `archive/2026-12-cleanup/` 并从本地删除。

## 产物从哪来

```
kernel-ark/liuqin-fedora（7.3.8 + Fedora 补丁 + 设备提交）
        │ push
        ▼
kernel-ark CI（liuqin.yml）──▶ liuqin-kernel-<commit>/（Image、dtb、模块）
        │
        ▼
本仓库 fedora-rootfs 工作流
  1. 下 Fedora Live ISO，核对官方校验，解出根
  2. 在 fedora:45 容器里把内核产物打成一个 RPM 装进树
  3. 整理树：根标记、machine-id、SELinux permissive
  4. 装配 boot.img（内核 + 设备树 + initramfs + ABL overlay）
  5. 生成 ext4 镜像 → Android sparse → boot.7z / rootfs.7z
        │
        ▼
刷机主机：fastboot flash boot_a boot.img
          fastboot flash userdata rootfs.simg
```

`linux/` 只做上游跟踪和补丁草稿，不参与设备构建；`linux/liuqin-7.4-test`
自带的 CI 只用于 7.4 测试内核，产物不刷到日常设备。

boot.img 里钉着这次构建的内核版本号，启动时和根里的
`/usr/share/liuqin/kernel.release` 比对；不一致就进入 initramfs 救援 shell。
所以 boot.img 和 rootfs 必须来自同一次构建、一起刷。

## 命令

```sh
# 刷机主机：核对、解开
sha256sum -c SHA256SUMS      # SHA256SUMS 在 liuqin-files-<sha> 里
7z x boot.7z
7z x rootfs.7z
fastboot flash boot_a   boot.img
fastboot flash userdata rootfs.simg
```

细节见 [`docs/INSTALL.zh-CN.md`](docs/INSTALL.zh-CN.md)，产物和构建过程见
[`docs/BUILD.zh-CN.md`](docs/BUILD.zh-CN.md)，当前状态见
[`docs/STATUS.zh-CN.md`](docs/STATUS.zh-CN.md)，上游工作见
[`docs/UPSTREAM.zh-CN.md`](docs/UPSTREAM.zh-CN.md)。
