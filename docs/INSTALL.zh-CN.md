# 刷机与更新

适用：Xiaomi Pad 6 Pro（liuqin，128G），Fedora 45 KDE Plasma Mobile，从 A 槽
启动，没有 Android。分区表保持原厂：`boot_a` 装内核，`userdata` 是唯一的数据
分区（卷标 `LIUQIN_ROOT` 的 ext4，根在 `native-root/` 下），没有 `/boot` 分区。

产物怎么来见 [`BUILD.zh-CN.md`](BUILD.zh-CN.md)。

## 0. 要刷什么

```
boot.img    → boot_a      内核、设备树、initramfs、ABL overlay
rootfs.simg → userdata    整个 Fedora 根文件系统（Android sparse 格式）
```

boot.img 里钉着这次构建的内核版本号，启动时和根里的 `kernel.release` 比对，
不一致就停在 initramfs 的救援 shell。所以两者必须来自同一次构建、一起刷。

## 1. 开始之前

- Bootloader 已解锁，能进 fastboot，电量 30% 以上；
- 分区表是原厂 V14 的那张；
- 刷 `userdata` 会清空数据分区（根和 `/home` 一起），先备份；
- 回滚靠上一套镜像：刷回旧的 `boot.img` + `rootfs.simg`，或者用 V14 线刷包恢复
  原厂系统。

## 2. 第一次安装或重装

产物是三个 artifact，可刷的两个就是两个 7z 文件本身：

```
boot.7z                 boot.img（内核、设备树、initramfs、ABL overlay）
                        + kernel-liuqin-<版本>.aarch64.rpm（见第 3 节）
rootfs.7z               rootfs.simg（整个根，Android sparse 格式）
liuqin-files-<sha>/     liuqin-device、liuqin-sensors 两个 RPM、SHA256SUMS、
                        fedora-report.txt、rootfs.manifest.gz、
                        native-root.hashes.gz、liuqin-firstboot.cpio.gz、
                        native-boot.identity
```

前两个用 `archive: false` 直传：artifact 名就是文件名（这版 upload-artifact 在该
模式下忽略 `name`），服务端不再压第二层，下载下来解开就是可刷的文件。`SHA256SUMS`
在 `liuqin-files` 里，校验的就是这两个 7z；7-Zip 解压时还会验包内 CRC。哪个构建
看 `liuqin-files` 里的 `fedora-report.txt`。

**Windows（PowerShell）**：

```powershell
# 先核对两个 7z：SHA256SUMS 从 liuqin-files 里取
Get-Content SHA256SUMS | ForEach-Object {
  $h, $f = $_ -split '\s+', 2
  "$f $((Get-FileHash $f -Algorithm SHA256).Hash.ToLower())"
}

7z x boot.7z
7z x rootfs.7z

fastboot flash boot_a   boot.img
fastboot flash userdata rootfs.simg
fastboot reboot
```

**Linux / macOS**：

```sh
sha256sum -c SHA256SUMS      # SHA256SUMS 从 liuqin-files 里取

7z x boot.7z
7z x rootfs.7z

fastboot flash boot_a   boot.img
fastboot flash userdata rootfs.simg
fastboot reboot
```

第一次启动会进 **plasma-setup**（KDE 的首次设置），创建用户、设语言时区。这条线
没有 gnome-initial-setup，也没有预置账户。

进桌面后做两件事：

```sh
# 1. 从 persist 分区取本机的 MAC、蓝牙地址、喇叭校准和传感器数据
#    （脚本随 liuqin-device 装在根里，不用再从刷机主机拷）
sudo liuqin-provision
sudo reboot

# 2. 镜像默认约 7 GiB，把它扩到整个 userdata
sudo resize2fs /dev/disk/by-partlabel/userdata
```

原厂 `persist` 分区可能留着没 replay 的 ext4 journal，这时内核对只读挂载会报
`recovery required on readonly filesystem`。脚本先试 `ro`，失败就退到 `ro,noload`，
打一条 warning 后照常取值，全程不写 persist。想彻底修掉，手动 replay 一次：

```sh
sudo umount /dev/disk/by-partlabel/persist 2>/dev/null
sudo mount -o rw /dev/disk/by-partlabel/persist /mnt && sudo umount /mnt
```

## 3. 只更新内核

`boot.7z` 里同时带着 `boot.img` 和这次构建的 `kernel-liuqin` RPM，所以这条路只需
要下载它一个。

**顺序不能反**：stage 1 会拿 boot.img 里钉住的 release 和根里的
`/usr/share/liuqin/kernel.release`（由这个 RPM 写入）比对，不一致就停在救援 shell。
所以先装包（在旧内核上装新的模块完全没问题），再刷 boot_a：

1. 平板上解开 `boot.7z`，装里面的内核包：

   ```sh
   sudo dnf install --nogpgcheck ./kernel-liuqin-7.3.8-0.1.g<commit>.aarch64.rpm
   ```

   包是本地打的、没有签名，所以要 `--nogpgcheck`。

2. 关机进 fastboot，`fastboot flash boot_a boot.img`，重启。

这条路不碰 `userdata`，数据保留。

如果顺序弄反了（只刷了 boot.img 没装包），系统会停在 stage 1 的救援 shell：屏幕
上是 BusyBox，UFS 全部只读；接了 USB 的话还有 `telnet 192.168.7.2 2323`
（stage 1 的开关是 UFS 只读校验，不是 `/etc/liuqin-rescue-enabled` 那个；见
[`RESCUE.zh-CN.md`](RESCUE.zh-CN.md)）。两种补救办法：从救援 shell 里重刷旧的
boot.img，或者进 fastboot 把 `rootfs.7z` 一起刷回去。

## 4. 更新用户态

树里的任何内容变了（固件、桌面、包）就要重跑 `fedora-rootfs` 工作流，boot.img 和
rootfs 一起换：

1. 备份 `/home`；
2. 跑工作流，下载新的 `boot.7z` 和 `rootfs.7z`（以及 `liuqin-files-*` 里的校验和）；
3. 按第 2 节解开、刷 `boot_a` 和 `userdata`；
4. 重启后按第 2 节做一次校准导入，再把 `/home` 放回去。

## 4.5 更新后快速检查

```sh
uname -r                       # 与 fedora-report.txt / boot.img 钉的版本一致
findmnt /                      # LABEL=LIUQIN_ROOT 的 ext4
monitor-sensor                 # 加速度计、环境光
speaker-test -D hw:0,0 -c 4 -r 48000 -F S24_LE -t sine -l 1
ls /sys/class/net/usb0         # stage-1 的 NCM gadget
```

触控、Wi-Fi、自动旋转按日常使用确认。真出问题时再抓
`systemctl --failed` 和 `journalctl -b -p err`。

## 5. 启动后检查

冷启动（断电再开，不是重启）逐项看：

| 项 | 怎么看 |
|---|---|
| 内核 | 面板或串口日志到 systemd；`uname -r` 是 `fedora-rootfs` 工作流报的那个版本 |
| 准入 | 没有停在 initramfs 救援 shell |
| 显示/触控 | 桌面出现；`/proc/interrupts` 有 `nt36523`；`/dev/input` 有事件节点 |
| Wi-Fi | 能连上；MAC 来自 persist |
| 音频 | `speaker-test -D hw:0,0 -c 4 -r 48000 -F S24_LE -t sine -l 1` 出声 |
| 根分区 | `findmnt /` 是 `LABEL=LIUQIN_ROOT` 的 ext4 |
| 桌面 | Plasma Mobile 能登录、能建用户 |

结果写回 [`STATUS.zh-CN.md`](STATUS.zh-CN.md)；没验证过的不要写成可用。

## 6. 回滚

| 情况 | 怎么做 |
|---|---|
| 新内核起不来 | 刷回旧的 boot.img（模块版本要一起回，装旧的 RPM） |
| 新用户态有问题 | 旧的 `boot.img` + `rootfs.simg` 一起刷回 |
| 回原厂 | V14 线刷包 `flash_all.sh` |

刷机主机上保留上一套 `boot.img` 和 `rootfs.simg`，回滚就靠它们。

## 7. 卡住了看哪里

- 停在 initramfs：USB 网络救援 `telnet 192.168.7.2 2323`，见
  [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md)；
- 需要从 stage-1 救援 shell 传文件：见
  [`archive/USB-TRANSFER.zh-CN.md`](archive/USB-TRANSFER.zh-CN.md)；
- 空间没长满：`sudo resize2fs /dev/disk/by-partlabel/userdata`；
- 准入被拒：救援 shell 里会有 `persistent root rejected: <原因>` 一行，最常见的
  是 `kernel release mismatch`（boot.img 和 rootfs 不是同一次构建）。
