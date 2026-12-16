# 进入 initramfs 救援 shell

stage 1 的 initramfs 自带 BusyBox、USB 网卡和 **telnet**（不是 SSH）。
它平时不会停在 shell：只有根文件系统校验失败时才会启动救援通道。

USB 传文件（HTTP + BusyBox wget、nc、TFTP）的详细步骤在
[`archive/USB-TRANSFER.zh-CN.md`](archive/USB-TRANSFER.zh-CN.md)；无 UDC /
sync_state pending 的历史诊断在
[`archive/USB-RESCUE-NO-UDC.zh-CN.md`](archive/USB-RESCUE-NO-UDC.zh-CN.md)。

## 触发条件

`initramfs/init` 在持久根校验失败后会：

- 建立 USB NCM/ECM 网卡，平板地址 `192.168.7.2`；
- 启动 `telnetd`，端口 `2323`；
- 只要 UFS 处于 fail-closed 状态，就保留这个 shell。

停在准入拒绝时，日志里会有 `persistent root rejected: <原因>`。最常见的是
`kernel release mismatch`：boot.img 里钉的内核版本和根里的 `kernel.release`
不是同一次构建，也就是 boot.img 和 rootfs 没有一起刷（只换内核时漏装了
`kernel-liuqin` 包，install 那步会顺手写这个文件）。

### 端口角色：stage 1 自己认领

板级 DT 把 `role-switch-default-mode` 设成 `host`（防止 ADSP 认不出的 dock 把
USB 全部拆掉），真正的角色要等 ADSP 上的 UCSI 起来才来。stage 1 没有 ADSP，
所以 `init` 主动把 dwc3 掰到外设侧：

- 首选 `/sys/kernel/debug/usb/<device>/mode`（dwc3 的 debugfs 开关，直接调
  `dwc3_set_mode()`，不经过连接器，也不需要 ADSP）；
- 退一步写 `/sys/class/usb_role/*/role`（开关由 PMIC 提供时也能用）；
- 每写一次失败或 UDC 还没出现就隔一秒重试，最多十次。

控制台相应会打印 `requested the peripheral role through ...`、
`UDC ... registered after forcing the peripheral role (...)` 或
`critical: no UDC even after forcing the peripheral role (...)`。
最后这句通常意味着内核里没有 `CONFIG_USB_DWC3_DUAL_ROLE`（debugfs 的 `mode`
文件只在该选项下创建），或者 debugfs 没挂上。

`usb0` 出现得晚也没关系：`ip link set up`、`192.168.7.2/24`、`udhcpd` 都由
`start_stage1_telnet()` 自己按需补上，它会在拿到地址后才开 `telnetd`。

## 生成一个只用于救援的 boot.img

准入看的是 boot.img 里钉的 `EXPECTED_RELEASE` 和根里的 `kernel.release` 是否
相等，所以做救援镜像只要故意钉一个对不上的值。先跑
`sh tools/fetch-aosp-mkbootimg.sh` 和 `sh tools/fetch-busybox-arm64.sh` 准备
本地工具（`tools/local/` 不再随工作区保留）：

```sh
sudo env EXPECTED_RELEASE=0-rescue \
  KERNEL_OUT="/path/to/liuqin-kernel-<commit>/kernel" \
  OUT_DIR="$PWD/out/rescue-boot" \
  AUDIO_TOPOLOGY="/path/to/Xiaomi-Pad-6-Pro-tplg.bin" \
  FIRMWARE_POOL="$PWD/device/firmware-pool" \
  WLAN_HSP2_TUPLE="$PWD/device/wlan-tuple" \
  STOCK_OVERLAY_DIR="$PWD/device/abl-analysis/dtbo" \
  STOCK_BASE_DIR="$PWD/device/abl-analysis/vendor_boot/dtbs" \
  MKBOOTIMG_DIR="$PWD/tools/local/aosp-mkbootimg" \
  sh tools/build-liuqin-fedora-boot.sh
```

产物：

```
out/rescue-boot/boot-liuqin-native.img   192 MiB
out/rescue-boot/liuqin-firstboot.cpio.gz
```

## 退出救援

救援 boot 只换 `boot_a`。处理完后刷回 CI 的正常 boot.img：

```sh
fastboot flash boot_a boot.img
fastboot reboot
```

## 注意

- 救援镜像故意让根校验失败；它不能用来正常启动系统。
- 如果 UFS 没能进入 fail-closed，init 会拒绝启动 telnet，只在本地控制台
  显示原因；这时不要强刷。
- 不要把救援镜像留在 `boot_a` 当日常启动镜像。

## 系统起来之后的 USB 救援通道

stage 1 的 shell 只在准入失败时出现；系统正常起来以后，维护通道是
`sudo liuqin-rescue on`（单元 `liuqin-usb-rescue.service`）。它不自己造网卡，
用的是 initramfs 在 stage 1 建好、跨 switch_root 留在内核里的 NCM gadget
（`usb0`，平板 `192.168.7.2`，刷机主机 `telnet 192.168.7.2 2323`）。

因此这条通道成立的前提是内核把 USB gadget 栈**内建**：initramfs 只有静态
BusyBox、没有模块树，`dwc3`/`dwc3-qcom`/`libcomposite`/`usb_f_ncm` 和
`usb_1_hsphy`（SNPS Femto v2）、`usb_1_qmpphy`（QMP combo）、eUSB2 repeater
都必须 `=y`。设备侧这几项都是 `=m`；缺了它们的镜像里 `usb0` 根本不会出现，
`liuqin-rescue on` 只会报 `Rescue is not listening`。

2026-11-29 起：

- kernel-ark 的 `liuqin-fedora` 把这一组全部改成内建（见该仓
  `redhat/configs/custom-overrides/generic/arm/aarch64/`）。
- `liuqin-usb-rescue start` 会兜底：`usb0` 不在时先把端口角色切回 device，
  必要时按 stage 1 的参数重建 configfs gadget，再等 `usb0` 出现；
  建不出来就直接报 `usb0 is missing` 并以失败退出，不再静默成功。
- 单元里的 `ExecStartPre` 会先 `modprobe` 这组模块，所以刷的是旧内核
  （这些还是模块）时这条通道也能手工救回来。
- `liuqin-rescue` 的监听检查在没装 iproute2 的树上退回 busybox `netstat`，
  不会再把“其实在监听”误报成 inactive。

排查顺序：`ls /sys/class/net/usb0` → `systemctl status liuqin-usb-rescue` →
`journalctl -b -u liuqin-usb-rescue` → `ls /sys/class/udc`、
`cat /proc/cmdline`（要看得到 `earlycon=simplefb` 的那一版启动串）。

### 显示 enabled 但 PuTTY 超时

先看 `usb0` 的地址还在不在（监听套接字会一直挂在旧地址上，所以
`ss -ltn` 有 192.168.7.2:2323 并不等于这个地址还在接口上）：

```sh
ip -br addr show usb0                 # 应该有 192.168.7.2/24
nmcli -t device status | grep usb0    # 不该是 connected
firewall-cmd --get-active-zones 2>/dev/null   # 装了 firewalld 的话，usb0 在 trusted
```

Fedora 的 NetworkManager 默认会接管新出现的以太网口，并按 DHCP 重新激活它：
这个口上唯一的 DHCP 服务器就是我们自己的 `udhcpd`，NM 拿到 192.168.7.10
的租约后就把 192.168.7.2 换掉，主机的 ARP 因此无人应答，PuTTY 表现为超时。
镜像里已经用 `/etc/NetworkManager/conf.d/99-liuqin-usb-rescue.conf` 把 `usb0`
设成 unmanaged，救援脚本再把接口挂进 firewalld 的 `trusted` zone。

如果主机那块网卡是 `169.254.x.x`（Windows 的自动专用地址），说明 DHCP 没成：
先在平板上 `pgrep -a udhcpd`，再在**主机**上给那张网卡配静态地址
`192.168.7.1/255.255.255.0`、网关留空，然后 `ping 192.168.7.2`。
不要把 `192.168.7.1` 也加到平板上——两端同地址会互相抢 ARP。

Windows 上要注意两件事：设备的 product 字符串（`liuqin rescue shell`）不等于
网卡名，网卡默认叫“以太网”/`Ethernet N`，而“未识别的网络”只是这个没有
DHCP/网关的网络的标签。`netsh` 用名字对不上时，换成
`netsh interface ipv4 show interfaces` 里的索引：

```
netsh interface ipv4 show interfaces          # 记下 Idx
netsh interface ipv4 set address name=12 static 192.168.7.1 255.255.255.0
```

在还没刷入这一版的机器上，可以手工验证/恢复：

```sh
sudo nmcli device set usb0 managed no
sudo ip addr replace 192.168.7.2/24 dev usb0
sudo systemctl restart liuqin-usb-rescue
```
