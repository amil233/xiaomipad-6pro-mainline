# 刷机与更新

适用：Xiaomi Pad 6 Pro（liuqin，128G），Fedora 45 KDE Plasma Desktop Edition，从
`boot_a` 启动。设备保持原厂分区布局：`boot_a` 装载内核、设备树、initramfs 和
ABL overlay；`userdata` 承载根和 `/home`（卷标 `LIUQIN_ROOT` 的 ext4，根在
`native-root/` 下）。产物说明见 [`BUILD.zh-CN.md`](BUILD.zh-CN.md)。

## 0. 要刷什么

```text
boot.img    → boot_a      内核、设备树、initramfs、ABL overlay
rootfs.simg → userdata    Fedora 根文件系统（Android sparse ext4）
```

启动时比对 boot.img 和根里的 `/usr/share/liuqin/kernel.release` 内核版本；
`boot.img` 与 `rootfs.simg` 按同一次构建成对刷入。

## 1. 开始之前

- Bootloader 已解锁，可进入 fastboot，电量 30% 以上；
- 分区表为原厂 V14；
- 刷写 `userdata` 前备份根和 `/home`；
- 准备上一套 `boot.img` + `rootfs.simg` 或原厂 V14 线刷包作为回滚资源。

## 2. 第一次安装或重装

产物：

```text
boot.7z               boot.img + kernel-liuqin-<版本>.aarch64.rpm
rootfs.7z             rootfs.simg
liuqin-files-<sha>/   liuqin-device、liuqin-sensors RPM、SHA256SUMS、报告和清单
```

`SHA256SUMS` 校验两个 7z；解压后刷机：

```sh
sha256sum -c SHA256SUMS
7z x boot.7z
7z x rootfs.7z
fastboot flash boot_a   boot.img
fastboot flash userdata rootfs.simg
fastboot reboot
```

Windows 上使用 `Get-FileHash -Algorithm SHA256` 核对后，执行同样的 7z 和
fastboot 命令。

首次启动进入 Plasma 首次设置（plasma-setup），创建用户并设置语言时区。进入
桌面后：

```sh
sudo liuqin-init       # 扩根、从 persist 导入 MAC/蓝牙/喇叭校准/传感器数据并关机
```

`liuqin-init` 依次执行 `resize2fs`（把根扩到整个分区）、`liuqin-provision`
（从 persist 读取 MAC、蓝牙地址、喇叭校准、传感器数据），随后 `sync`、等待
5 秒并默认执行 `poweroff`。请关机完成后重新开机；传感器 registry 在下一次
冷开机后由 SLPI 重新读取。之所以不用自动 warm reboot，是因为首次扩根后直接
重启曾在实机上触发 UFS 链路错误，见
[`UFS-LINK-INCIDENT.zh-CN.md`](UFS-LINK-INCIDENT.zh-CN.md)。
`--no-shutdown` 执行扩根和导入并停留在当前系统（旧的 `--no-reboot` 仍兼容）；
`--reboot` 可显式选择 warm reboot，主要用于测试。`liuqin-provision` 和手动
`resize2fs` 继续作为独立工具使用。喇叭校准文件就绪后 UCM/PipeWire 将外放设备
暴露出来。

原厂 `persist` 带 ext4 journal 时，脚本按 journal 状态选择只读挂载并采用
`ro,noload` 保护数据。需要彻底修复时手动回放：

```sh
sudo umount /dev/disk/by-partlabel/persist 2>/dev/null
sudo mount -o rw /dev/disk/by-partlabel/persist /mnt && sudo umount /mnt
```

## 3. 只更新内核

`boot.7z` 同时包含新 `boot.img` 和 `kernel-liuqin` RPM。按先安装 RPM、再刷
`boot_a` 的顺序操作：

```sh
7z x boot.7z
sudo dnf install --nogpgcheck ./kernel-liuqin-*.aarch64.rpm
fastboot flash boot_a boot.img
fastboot reboot
```

本地构建的 RPM 通过 `--nogpgcheck` 安装。该步骤更新 `boot.img` 与内核 RPM；
`userdata` 保持原样。救援 shell 可以重刷旧的 `boot.img`，或把 `rootfs.7z` 一起
刷回。救援连接见 [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md)。

从 Fedora 稳定线换到主线测试线（或反向）也沿用这条路径：选择来源后取该次
的 `boot.7z`，安装其中的 `kernel-liuqin` RPM 再刷 `boot.img`。两条线的产物
结构相同，rootfs 不因内核来源不同而需要重刷。来源选择方式见
[`BUILD.zh-CN.md`](BUILD.zh-CN.md)。

## 4. 更新用户态

树里的固件、桌面或软件包变化时，重跑 `fedora-rootfs`，boot.img 和 rootfs
一起换：

1. 备份 `/home`；
2. 跑工作流，下载新的 `boot.7z`、`rootfs.7z` 和 `liuqin-files-*` 的校验和；
3. 按第 2 节解开并刷 `boot_a`、`userdata`；
4. 重启后按第 2 节导入校准并恢复 `/home`。

## 5. 更新后检查

```sh
uname -r                                  # 与构建版本一致
findmnt /                                 # LABEL=LIUQIN_ROOT 的 ext4
monitor-sensor                            # 加速度计、环境光
speaker-test -D hw:0,0 -c 4 -r 48000 -F S24_LE -t sine -l 1
ls /sys/class/net/usb0                    # stage-1 的 NCM gadget
```

日常使用中确认触控、Wi-Fi、自动旋转；检查 `systemctl --failed` 和
`journalctl -b -p err`。

## 6. 回滚

| 项 | 怎么做 |
|---|---|
| 内核回滚 | 刷回旧的 `boot.img`，并装回对应内核 RPM |
| 用户态回滚 | 旧的 `boot.img` + `rootfs.simg` 一起刷回 |
| 原厂恢复 | 用 V14 线刷包执行 `flash_all.sh` |

刷机主机保留上一套 `boot.img` 和 `rootfs.simg` 作为回滚镜像。

## 7. 排查

- 遇到 initramfs 启动路径：使用 USB 网络救援 `telnet 192.168.7.2 2323`，见
  [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md)；
- 根分区扩展：`sudo resize2fs /dev/disk/by-partlabel/userdata`；
- 根文件系统出现 `EXT4-fs error ... Directory block failed checksum`：通常发生在
  UFS 连续报错并强制断电之后，普通重启无法修复；不需要保留数据时直接重刷干净的
  `rootfs.simg`，需要保留数据时先备份，再重刷或离线运行 `e2fsck`；
- 救援 shell 显示 `persistent root rejected: <原因>`；其中
  `kernel release mismatch` 对应 boot.img 和根里的内核版本配对问题，按同一次
  构建重刷 `boot.img` 与 `rootfs.simg`。
