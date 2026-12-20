# initramfs 救援与 USB 通道

stage 1 的 initramfs 自带静态 BusyBox、USB 网卡和 telnet（端口 2323）。
只有根文件系统校验失败时才会进入救援 shell。

## 触发与连接

- 持久根校验失败后，init 建立 USB NCM/ECM 网卡 `usb0`，平板地址
  `192.168.7.2/24`，启动 `telnetd`；只要 UFS 处于 fail-closed 状态，shell
  保持可用。
- 日志中的 `persistent root rejected: <原因>` 说明准入被拒，最常见的是
  `kernel release mismatch`（boot.img 与根里的 `kernel.release` 不一致）。
- 主机连接：`telnet 192.168.7.2 2323`。

### 端口角色

板级 DT 的 `role-switch-default-mode = "host"` 用于等 ADSP 启动；stage 1
没有 ADSP，init 主动把 dwc3 切到外设侧：

- 首选写 `/sys/kernel/debug/usb/<device>/mode`；
- 退回写 `/sys/class/usb_role/*/role`；
- 失败或 UDC 未出现时每秒重试，最多十次。

控制台会打印 `requested the peripheral role through ...` 或
`UDC ... registered after forcing the peripheral role`。出现
`no UDC even after forcing ...` 时检查内核是否启用
`CONFIG_USB_DWC3_DUAL_ROLE`，以及 debugfs 是否已挂载。`usb0` 出现较晚时，
`start_stage1_telnet()` 会补上链路、地址和 `udhcpd`，拿到地址后再开 telnetd。

## 生成只用于救援的 boot.img

准入比较的是 boot.img 里的 `EXPECTED_RELEASE` 与根里的 `kernel.release`；
救援镜像故意令两者不匹配，从而停在 stage 1。先准备本地工具：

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

救援 boot 只刷到 `boot_a`；处理完后刷回正常的 boot.img：

```sh
fastboot flash boot_a boot.img
fastboot reboot
```

## 系统启动后的 USB 救援通道

系统正常启动后，用 `sudo liuqin-rescue on` 打开维护通道（单元
`liuqin-usb-rescue.service`）。它复用 stage 1 建立并跨 `switch_root` 保留的
`usb0`，主机仍通过 `192.168.7.2:2323` 连接。

通道要求内核内建 USB gadget 栈：`dwc3`、`dwc3-qcom`、`libcomposite`、
`usb_f_ncm`、`usb_1_hsphy`、`usb_1_qmpphy`、eUSB2 repeater 均为 `=y`。
kernel-ark 的 `liuqin-fedora` 和 linux 的 `liuqin-7.4-test` 都已在设备配置中内建这一组。`liuqin-usb-rescue`
会在 `usb0` 缺失时尝试切换角色并重建 gadget，失败则报 `usb0 is missing`；
单元会在启动前 `modprobe` 这组模块，旧内核上也能工作。

排查顺序：

```sh
ls /sys/class/net/usb0
systemctl status liuqin-usb-rescue
journalctl -b -u liuqin-usb-rescue
ls /sys/class/udc
cat /proc/cmdline
```

### 显示已连接但主机超时

先确认 `usb0` 还持有 `192.168.7.2/24`，且没有被 NetworkManager 重新激活：

```sh
ip -br addr show usb0
nmcli -t device status | grep usb0
```

镜像通过 `/etc/NetworkManager/conf.d/99-liuqin-usb-rescue.conf` 将 `usb0`
设为 unmanaged，并把接口加入 firewalld 的 trusted zone。

如果主机网卡是 `169.254.x.x`，先确认平板上 `pgrep -a udhcpd` 在运行，再在
主机侧给对应网卡配置静态地址 `192.168.7.1/24`（网关留空），然后
`ping 192.168.7.2`。平板不要配置 `192.168.7.1`。

Windows 上设备名可能是“以太网 N”，用接口索引配置：

```text
netsh interface ipv4 show interfaces
netsh interface ipv4 set address name=<Idx> static 192.168.7.1 255.255.255.0
```

## 注意

- 救援镜像故意让根校验失败，只用于救援，不要留在 `boot_a` 作为日常镜像。
- 如果 UFS 没有进入 fail-closed，init 不会开启 telnet，只在本地控制台显示
  原因；此时不要强行刷写。
