# 通过 stage-1 USB telnet 传输文件

## 前提

stage-1 rescue shell 是 USB NCM/ECM 上的 BusyBox telnet：

- 设备：`usb0` = `192.168.7.2/24`
- 主机：USB 网卡通常由 udhcpd 分配 `192.168.7.10/24`
- 主机没有拿到地址时，可手动：

```sh
sudo ip addr add 192.168.7.1/24 dev <usb-iface>
sudo ip link set <usb-iface> up
```

先确认：

```sh
ip -br addr
ping 192.168.7.2
telnet 192.168.7.2 2323
```

## 方法 1：HTTP + BusyBox wget（推荐）

在主机上，把要传的文件放在一个目录：

```sh
cd /path/to/files
python3 -m http.server 8000 --bind 0.0.0.0
```

在设备的 telnet 里：

```sh
# 先看 applet 是否存在
busybox --list | grep -E '^(wget|nc|tftp|tar|gzip)$'

# /run 是 tmpfs，肯定可写
cd /run
busybox wget -O kernel-liuqin.rpm \
    http://192.168.7.10:8000/kernel-liuqin-*.aarch64.rpm
```

如果主机地址是 `192.168.7.1`，把 URL 改成 `http://192.168.7.1:8000/...`。
主机防火墙要放行 8000/tcp。

## 方法 2：netcat

主机：

```sh
# 不同发行版的 nc 参数不同，二选一
nc -l -p 8000 < file
nc -l 8000 < file
```

设备：

```sh
busybox nc 192.168.7.10 8000 > /run/file
```

## 方法 3：TFTP

主机（有 tftpd 或 BusyBox tftpd）：

```sh
busybox tftpd -c /path/to/files
```

设备：

```sh
busybox tftp -g -r file -l /run/file 192.168.7.10
```

## 方法 4：小文件直接粘贴

base64：

```sh
# 主机
base64 file
# 设备
busybox base64 -d > /run/file
```

不适合 RPM/模块包，只适合小配置。

## 传到持久 rootfs

rescue 里 UFS 默认是只读的。先确认分区：

```sh
ls -l /dev/disk/by-label/LIUQIN_ROOT
ls -l /dev/sd*
```

需要写入时才打开：

```sh
blockdev --setrw /dev/sda
blockdev --setrw /dev/sdaX
mkdir -p /mnt/root
mount -t ext4 /dev/disk/by-label/LIUQIN_ROOT /mnt/root
```

根在 `native-root/` 下：

```sh
ls /mnt/root/native-root
cp /run/file /mnt/root/native-root/var/tmp/
sync
umount /mnt/root
```

**注意**：手动 `blockdev --setrw` 绕过了 stage-1 的 fail-closed 锁；只在明确知道自己在做什么时使用。

## 用 RPM 更新内核

最简单、最安全的顺序：

1. 把 `kernel-liuqin-*.aarch64.rpm` 传到 rootfs 的 `/var/tmp`；
2. 启动原来的 Fedora 系统（旧内核）；
3. 在系统里安装：

```sh
sudo dnf install --nogpgcheck /var/tmp/kernel-liuqin-*.aarch64.rpm
```

4. 刷同一构建的 `boot.img` 到 `boot_a`；
5. 重启。

如果必须在 rescue 里安装，可以尝试：

```sh
mount -t proc proc /mnt/root/native-root/proc
mount -t sysfs sys /mnt/root/native-root/sys
mount --bind /dev /mnt/root/native-root/dev
chroot /mnt/root/native-root /usr/bin/rpm -Uvh --noscripts /var/tmp/kernel-liuqin-*.rpm
```

但这依赖 rootfs 里的 rpm 和动态库，失败时不要继续写；优先用原系统安装。

## 不要做的事

- 不要把文件写到 `/tmp` 以外还指望重启后还在；`/run`/`/tmp` 是 RAM。
- 不要只复制 RPM 而不刷匹配的 `boot.img`；release 必须两边一致。
- 不要在没有备份 boot_a 的情况下覆盖 rootfs。
