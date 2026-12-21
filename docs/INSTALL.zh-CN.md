# 刷机与更新

适用：Xiaomi Pad 6 Pro（liuqin，128G），Fedora 45 KDE Plasma Desktop Edition，从
`boot_a` 启动，没有 Android。分区保持原厂：`boot_a` 装内核，`userdata` 是
唯一数据分区（卷标 `LIUQIN_ROOT` 的 ext4，根在 `native-root/` 下），没有
单独的 `/boot` 分区。产物说明见 [`BUILD.zh-CN.md`](BUILD.zh-CN.md)。

## 0. 要刷什么

```text
boot.img    → boot_a      内核、设备树、initramfs、ABL overlay
rootfs.simg → userdata    Fedora 根文件系统（Android sparse ext4）
```

boot.img 中的内核版本号与根里的 `/usr/share/liuqin/kernel.release` 不一致时，
启动会停在 initramfs 救援 shell。两者必须来自同一次构建、一起刷。

## 1. 开始之前

- Bootloader 已解锁，能进 fastboot，电量 30% 以上；
- 分区表是原厂 V14 的那张；
- 刷 `userdata` 会清空根和 `/home`，先备份；
- 回滚需要上一套 `boot.img` + `rootfs.simg`，或原厂 V14 线刷包恢复。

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

Windows 上用 `Get-FileHash -Algorithm SHA256` 核对后，执行相同的 7z 和
fastboot 命令。

首次启动进入 Plasma 首次设置（plasma-setup），创建用户并设置语言时区。进入
桌面后：

```sh
sudo liuqin-init       # 扩根、从 persist 导入 MAC/蓝牙/喇叭校准/传感器数据并重启
```

`liuqin-init` 依次执行 `resize2fs`（把根扩到整个分区）、`liuqin-provision`
（从 persist 读取 MAC、蓝牙地址、喇叭校准、传感器数据）然后自动重启；
加 `--no-reboot` 只做前两步。`liuqin-provision` 和手动 `resize2fs` 仍可单独使用。
喇叭校准文件就绪后 UCM/PipeWire 才会把外放设备暴露出来，传感器 registry 也要
重启后才会被 SLPI 重新读取。

原厂 `persist` 有未 replay 的 ext4 journal 时，脚本先试只读挂载，失败后退到
`ro,noload`，不写 persist。需要彻底修复时手动 replay：

```sh
sudo umount /dev/disk/by-partlabel/persist 2>/dev/null
sudo mount -o rw /dev/disk/by-partlabel/persist /mnt && sudo umount /mnt
```

## 3. 只更新内核

`boot.7z` 同时包含新 `boot.img` 和 `kernel-liuqin` RPM。**先安装 RPM，再刷
boot_a**：

```sh
7z x boot.7z
sudo dnf install --nogpgcheck ./kernel-liuqin-*.aarch64.rpm
fastboot flash boot_a boot.img
fastboot reboot
```

RPM 是本地产物，未签名，所以需要 `--nogpgcheck`。这一步不碰 `userdata`。
如果顺序反了，系统停在 stage 1 救援 shell；可从救援 shell 重刷旧的
boot.img，或进 fastboot 把 `rootfs.7z` 一起刷回。救援连接见
[`RESCUE.zh-CN.md`](RESCUE.zh-CN.md)。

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

再按日常使用确认触控、Wi-Fi、自动旋转；异常时看 `systemctl --failed` 和
`journalctl -b -p err`。

## 6. 回滚

| 情况 | 怎么做 |
|---|---|
| 新内核起不来 | 刷回旧的 `boot.img`，并装回对应内核 RPM |
| 新用户态有问题 | 旧的 `boot.img` + `rootfs.simg` 一起刷回 |
| 回原厂 | 用 V14 线刷包执行 `flash_all.sh` |

刷机主机保留上一套 `boot.img` 和 `rootfs.simg` 作为回滚镜像。

## 7. 卡住了看哪里

- 停在 initramfs：使用 USB 网络救援 `telnet 192.168.7.2 2323`，见
  [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md)；
- 根分区未扩满：`sudo resize2fs /dev/disk/by-partlabel/userdata`；
- 准入被拒：救援 shell 会显示 `persistent root rejected: <原因>`，常见为
  `kernel release mismatch`，即 boot.img 和根里的内核版本不是同一次构建。
