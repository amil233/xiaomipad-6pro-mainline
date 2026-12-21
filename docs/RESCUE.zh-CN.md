# initramfs 救援与 USB 通道

stage 1 的 initramfs 自带静态 BusyBox、USB 网卡和 telnet（端口 2323）。
根文件系统校验被拒时 init 启动救援 shell。

## 触发与连接

- 持久根校验被拒后，init 建立 USB NCM/ECM 网卡 `usb0`，平板地址
  `192.168.7.2/24`，启动 `telnetd`；UFS 处于 fail-closed 状态时 shell 保持可用。
- 日志中的 `persistent root rejected: <原因>` 对应准入校验；其中
  `kernel release mismatch` 对应 boot.img 与根里 `kernel.release` 的版本配对。
- 主机连接：`telnet 192.168.7.2 2323`。

### 端口角色

板级 DT 的 `role-switch-default-mode = "host"` 用于等待 ADSP 启动；stage 1 阶段
init 主动把 dwc3 切到外设侧：

- 首选写 `/sys/kernel/debug/usb/<device>/mode`；
- 备用路径写 `/sys/class/usb_role/*/role`；
- 每秒重试，最多十次，直到 UDC 出现。

控制台会打印 `requested the peripheral role through ...` 或
`UDC ... registered after forcing the peripheral role`。出现
`no UDC even after forcing ...` 时检查内核的 `CONFIG_USB_DWC3_DUAL_ROLE` 和
debugfs 挂载状态。`usb0` 出现较晚时，`start_stage1_telnet()` 会补上链路、地址
并启动 `udhcpd`，拿到地址后开启 telnetd。

## 生成用于救援的 boot.img

准入比较 boot.img 里的 `EXPECTED_RELEASE` 与根里的 `kernel.release`；救援镜像
将 `EXPECTED_RELEASE` 设为 `0-rescue`，让启动进入 stage 1。先准备本地工具：

```sh
sh tools/fetch-aosp-mkbootimg.sh
sh tools/fetch-busybox-arm64.sh
```

再用已知内核产物构建：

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

```text
out/rescue-boot/boot-liuqin-native.img
out/rescue-boot/liuqin-firstboot.cpio.gz
```

救援 boot 写入 `boot_a`；处理完成后刷回正常的 boot.img：

```sh
fastboot flash boot_a boot.img
fastboot reboot
```

## 系统启动后的 USB 救援通道

系统正常启动后，用 `sudo liuqin-rescue on` 打开维护通道（单元
`liuqin-usb-rescue.service`）。它复用 stage 1 建立并跨 `switch_root` 保留的
`usb0`，主机通过 `192.168.7.2:2323` 连接。

通道所需内核模块在设备配置中内建：`dwc3`、`dwc3-qcom`、`libcomposite`、
`usb_f_ncm`、`usb_1_hsphy`、`usb_1_qmpphy`、eUSB2 repeater 均为 `=y`。
linux 的 `liuqin-7.4-test` 与 kernel-ark 的 `liuqin-fedora` 都包含这一组配置。
`liuqin-usb-rescue` 处理 `usb0` 角色切换与 gadget 重建，并输出
`usb0 is missing` 诊断信息；单元在启动前 `modprobe` 这组模块，kernel-ark 回退
内核同样适用。

排查顺序：

```sh
ls /sys/class/net/usb0
systemctl status liuqin-usb-rescue
journalctl -b -u liuqin-usb-rescue
ls /sys/class/udc
cat /proc/cmdline
```

### 连接排查

确认 `usb0` 保持 `192.168.7.2/24`；镜像通过
`/etc/NetworkManager/conf.d/99-liuqin-usb-rescue.conf` 将 `usb0` 设为 unmanaged，
并将其加入 firewalld 的 trusted zone。

主机网卡显示 `169.254.x.x` 时，先确认平板上 `pgrep -a udhcpd` 在运行，再在主机
侧给对应网卡配置静态地址 `192.168.7.1/24`（网关留空），然后
`ping 192.168.7.2`。平板使用 `192.168.7.2/24`，主机使用 `192.168.7.1/24`。

Windows 上设备名可能是“以太网 N”，用接口索引配置：

```text
netsh interface ipv4 show interfaces
netsh interface ipv4 set address name=<Idx> static 192.168.7.1 255.255.255.0
```

## 注意

- 救援镜像使用 `EXPECTED_RELEASE=0-rescue` 进入 stage 1；救援完成后刷回正常
  boot.img，让 `boot_a` 回到日常内核。
- UFS 进入 fail-closed 状态时 init 开启 telnet；UFS 处于正常状态时启动原因输出
  到本地控制台，按正常刷机流程继续。