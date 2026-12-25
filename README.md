# xiaomipad-6pro-mainline（liuqin-installer-fedora）

Xiaomi Pad 6 Pro（liuqin，128G）上的 Fedora 45 KDE 单系统。内核回到
`kernel-ark` 仓库的 `liuqin-fedora`（Fedora `fedora-7.3` / `kernel-7.3.11-0`
+ 设备提交）；当前实机仍运行 7.4 测试内核
`kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7`，7.3 回退产物待构建验证。设备从
`boot_a` 启动。

设备保持原厂分区布局：`boot_a` 装 boot.img；`userdata` 承载根和 `/home`
（ext4，卷标 `LIUQIN_ROOT`，根在 `native-root/` 下）。

## 内核来源

来源和当前选择都在 `kernel/source.json`：默认是 Fedora 稳定线
`kernel-ark/liuqin-fedora`，主线测试线 `linux-liuqin/liuqin-7.4-test` 也在
目录里。两条线的内核 CI 产物结构相同，装配方式不变。切换来源只需把
`default` 改成 `linux-liuqin`（或改回 `kernel-ark`）后推送，工作流会按选中的
来源取产物；不需要复制工作流或改动 rootfs 脚本。

## 产物

```text
当前来源的内核 CI ──> 内核产物（Image、dtb、模块树）
                                        │
                                        ▼
本仓库 fedora-rootfs 工作流
  1. 下载 Fedora Live ISO，核对官方校验，解出根
  2. 从模块树现场构建 kernel-liuqin RPM 并装入树
  3. 整理树并装配 boot.img
  4. 生成 ext4 根镜像 → boot.7z / rootfs.7z
                                        │
                                        ▼
fastboot flash boot_a boot.img
fastboot flash userdata rootfs.simg
```

设备镜像使用当前来源的内核产物。boot.img 固定构建时的内核版本号，启动时
与根里的 `/usr/share/liuqin/kernel.release` 比对；boot.img 与 rootfs 使用同一次
构建产物。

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
- [`ROADMAP`](docs/ROADMAP.zh-CN.md)：工作优先级与迁移记录
- [`BUILD`](docs/BUILD.zh-CN.md)：产物与构建链
- [`INSTALL`](docs/INSTALL.zh-CN.md)：刷机、更新、回滚
- [`RESCUE`](docs/RESCUE.zh-CN.md)：initramfs 救援
- [`KERNEL-WORKFLOW`](docs/KERNEL-WORKFLOW.zh-CN.md)：内核 git / b4 流程
- [`UPSTREAM`](docs/UPSTREAM.zh-CN.md)：上游化状态
