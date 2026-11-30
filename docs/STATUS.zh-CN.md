# 状态（2026-11-29，Fedora 分支）

这条分支做的是把平板从 Ubuntu + GNOME 换成 Fedora 45 KDE Plasma Mobile。根、
boot.img 和内核包已经在真机上启动过（2026-11-27），传感器链在 11-28 跑通。
2026-11-29 起内核改由 kernel-ark 的 `liuqin-fedora` 构建；同一批已经在真机上
启动过（见下面的 11-29 一节），下面分开写已经验证的和还没验证的。

会变的数字（内核版本、镜像哈希）不写死，用命令现场查。

## 2026-11-29：内核换到 kernel-ark

内核仓从设备 fork（`linux-sm8450-liuqin`）换成 kernel-ark 的 `liuqin-fedora`：
官方 `fedora-7.3` 的快照（7.3.6 + Fedora 补丁），设备内容按
`liuqin-migration.md` 拆成一条逻辑提交序列。对这条线的影响：

- 设备选项和模块裁剪改由内核仓 `redhat/configs` 的 Fedora 配置层生成，集成仓
  不再带任何配置碎片；
- 触控驱动改成内建：它读 `saved_command_line` 选固件，这个符号不导出给模块；
- 喇叭功放 CS35L41 重新编进内核（Fedora 的 aarch64 配置默认把它关掉），音频
  这批才有得验；
- zram 保留，Fedora 的 root 用它做 swap。

平板上次刷的还是切换前的内核（`7.3.0-gb746...`）。这一批要重新出 boot.img 和
rootfs.simg，刷完按 [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) 第 4.7 节验。

装配流程也按“驱动是模块”这一事实补了几处（`liuqin-slpi` 先显式
`modprobe qcom_q6v5_pas`；内核包落地时核对设备模块清单；设备包确保 Cirrus 的
DSP 固件在树里，Fedora 把它拆成 `cirrus-audio-firmware` 子包）。启动路径本身
（UFS、PHY、GCC、RPMH、icc、pinctrl、ext4）在内核里全是内建，不依赖模块。

## 2026-11-29：kernel-ark 内核第一次上机

刷 `boot_a` + `userdata` 后能进系统、能建用户，根、桌面、准入都过了。同时暴露
三个问题，原因都在"内核配置/启动串照搬了 Fedora 默认值"这一侧，已修：

| 现象 | 原因 | 修在哪 |
|---|---|---|
| 开机控制台字号很小，第一屏只占屏幕一角 | Fedora 不编译额外字体，earlycon/fbcon 用 8x16（309 ppi 下约 1.3 mm 高）；启动串还被删成 `console=tty0 rootwait panic=15`，没有 `earlycon=simplefb` | kernel-ark 补 `CONFIG_FONTS`/`CONFIG_FONT_8x16`/`CONFIG_FONT_TER16x32`；集成仓把 `device/native-bootargs.txt` 恢复成板级 DTS 那一串 |
| 开机有红色报错（systemd 单元失败） | 同一处启动串丢了 `qcom_q6v5_pas.slpi_auto_boot=0`（这个参数在 kernel-ark 里存在），SLPI 在用户态就绪前被自动拉起 | 启动串恢复；`liuqin-slpi` 仍按原逻辑接管 |
| `sudo liuqin-rescue on` 报 `Rescue is not listening` | initramfs 没有模块树，而 Fedora 把 gadget 栈全编成模块，stage 1 建不出 `usb0`；旧内核上这些是内建的 | kernel-ark 把 `USB_GADGET`/`USB_CONFIGFS`/`USB_DWC3`/`USB_DWC3_QCOM`、Femto v2 HS PHY、QMP combo PHY、eUSB2 repeater、`TYPEC` 改成内建；`liuqin-usb-rescue` 加兜底和显式报错 |

红色报错的具体单元还没逐条抄下来；复测时 `systemctl --failed` 和
`journalctl -b -p err` 一起看。这三个修都要重出 boot.img，只刷 rootfs 没用。

## 已经跑通的（都在 CI 上）

下表是切换前那次构建（2026-11-26）的数字；换内核后以 CI 报告里的新数字为准。

| 项 | 现状 |
|---|---|
| 取自 Live ISO 的根 | Fedora 45 KDE Mobile，ext4（ISO 里那层是 EROFS，解开就是根）；131,266 个文件、1713 个包、6107 MiB |
| 内核包 | `kernel-liuqin` RPM 装进树：756 个模块，树降到 5377 MiB（Fedora 自带内核和 `/boot` 已清掉） |
| 根整理 | marker、`machine-id` 清空、SELinux permissive，`native-root.hashes` 已生成 |
| 桌面 | `plasma-mobile 6.8.1`、`plasma-workspace 6.8.1`、`plasma-setup 6.8.1`、登录管理器 `plasmalogin` |
| 传感器用户态 | `hexagonrpcd`（2 份补丁）、`libssc`、`iio-sensor-proxy` 3.9（6 份补丁）都编出来了，打成 `liuqin-sensors`，替换 Fedora 自带的 iio-sensor-proxy，随 `liuqin-slpi` 一起启用 |
| 产物打包 | 可刷的两个文件各自一个 7z（`boot.7z`、`rootfs.7z`），按 `archive: false` 分别上传，下载页上不再是一个大 zip、也不会混进 .gz 和报告；RPM、校验和、报告、清单走 `liuqin-files` |
| 整条流水线 | 一次跑通（16 分 44 秒）：boot.img 192 MiB、ext4 镜像 7,584,350,208 字节（约 7.06 GiB）、`rootfs.tgz` 约 2.25 GiB、切成 2 片（1.9 GiB + 352 MiB） |
| 版本钉住 | boot.img 里 `expected_release=7.3.0-gb746af962d0c`，与树里的 `kernel.release` 一致 |

## 真机上已经验证的（2026-11-27，第一次刷机）

| 项 | 结果 |
|---|---|
| 启动 | 刷 `boot_a` + `userdata` 后进到 **plasma-setup** 的建用户界面，说明准入、initramfs、systemd、显示都过了 |
| 根分区 | `resize2fs /dev/disk/by-partlabel/userdata` 正常，`df -h` 显示 `/dev/sda36` 105 GiB |
| 包管理 | `dnf upgrade` 可用（Fedora 仓库能连上、能装） |
| Wi-Fi | **没跑 `provision-liuqin-from-persist.sh` 就已经可用** |

## 传感器：已在真机上跑通（2026-11-28）

`provision` 之后**必须重启一次**：DSP 的传感器列表是开机那一刻按 registry 建的，
provision 是之后才把 206 个文件写进 `/var/lib/liuqin-sensors/registry` 的。不重启
`ssccli` 只会得到 `Unable to initialize ... UNKNOWN`（libssc 连上了 SSC、看到了内置的
`registry` 传感器，但列表里没有加速度计），代理也就起不来。

重启后的实测输出：

```
+++ iio-sensor-proxy appeared
=== Has accelerometer (orientation: undefined, tilt: face-up)
=== Has ambient light sensor (value: 0.000000, unit: lux)
=== No proximity sensor
=== No compass
    Light changed: 35.599998 (lux)
```

| 项 | 结果 |
|---|---|
| D-Bus 上的 `net.hadess.SensorProxy` | 出现 |
| 加速度计 | 有数据（平放时 `tilt: face-up`、方向 `undefined` 属正常） |
| 环境光 | 35.6 lux |
| 接近/指南针 | 无（本机没有这两个传感器，符合预期） |
| 代理用的是哪份二进制 | `/usr/libexec/liuqin-iio-sensor-proxy`（drop-in 覆盖 `ExecStart`，发行包那份未打补丁的不参与） |

桌面旋转也验证过（2026-11-28）：把平板转过去，Plasma Mobile 的屏幕自动跟着转，
说明 KWin 通过 `libqtsensors_iio-sensor-proxy.so` 读到了代理，方向矩阵也对。

Wi-Fi 能用但不代表地址是稳定的。接口名是 `wlp1s0`（systemd 的可预测命名），
persist 里的文件写的却是 `wlan0=...`。

**已经确认（2026-11-27）：MAC 重启后不变**，所以地址这套可以往后放——路由器看到的
是同一台设备，静态 DHCP、租约、MAC 白名单都稳定。只是和机身上印的不一致，没有实际
影响。等真正需要（比如要设备树里写死地址）再回来做。

原先的担心是：ath11k 在没有从设备树或 persist 拿到本机地址时，用的是驱动自己生成的
地址，如果每次启动都变就会破坏上面那些东西：

```sh
ip link show wlp1s0 | grep ether     # 记下地址，重启，再看一次
```

- 每次一样：只是和原厂地址不同，网络身份稳定，这件事可以往后放；
- 每次不一样：路由器每次发新租约、静态 DHCP/端口转发/家长控制都会失效，企业 Wi-Fi
  和需要 MAC 白名单的网络每次都要重新认证，同一网段里还会留下大量过期租约。这时候
  才值得把 persist 的地址写进去。

## 还没验证的

| 项 | 状态 | 说明 |
|---|---|---|
| kernel-ark 内核 | 已启动（11-29） | 7.3.6 能进系统、建用户；控制台字号、SLPI 启动和 USB 救援三处已修，等重刷复测 |
| 显示 / 触控 | 显示已验证 | 11-27 进到 plasma-setup；触控驱动这批改成内建，要复测 |
| Wi-Fi / 蓝牙 | Wi-Fi 已验证 | 没跑 provision 就能用；蓝牙地址来自 persist，还未单独验 |
| 音频 | 未验证 | 拓扑、UCM2、CS35L41 都已齐，这批第一次能真正验 |
| 传感器 | 已验证（11-28） | 换内核后要复测 |
| 电源键 / 指纹 / 相机 | 未验证 | 按 [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) 第 4.7 节逐项看 |
| 首次设置 | 已验证 | 11-27 进到 plasma-setup 建用户 |

## 已知问题 / 待办

| 项 | 现状 |
|---|---|
| 设备载荷 | 固件、WLAN 板数据、UCM2 打成 `liuqin-device`；`hexagonrpcd`、`libssc`、打过补丁的 `iio-sensor-proxy` 打成 `liuqin-sensors`。电源键、指纹、相机还没逐项验 |
| 传感器栈 | 已移植并在 11-28 验证（见上一节）；换内核这批复测，重点看 `liuqin-slpi` 和 `hexagonrpcd` 是否照常起 |
| SELinux | 先 permissive；策略和标签没打全之前不收紧 |
| 自动登录 | `etc/plasmalogin.conf` 里有 autologin 相关配置，树里没有人类账户，第一次启动走 plasma-setup，上机时确认 |
| 自动锁屏后触摸失效 | 开着自动锁屏、长时间无操作后熄屏，再唤醒时系统活着（长按电源能弹出登录框）但触摸没有事件。**关闭自动锁屏后不再触发**，属于体验问题，暂不阻塞；根因未定位（怀疑是挂起/恢复时触摸驱动的恢复顺序，见驱动里 `nvt_ts_resume` 对面板就绪的依赖）。要用时要能输入，先 `sudo systemctl mask sleep.target suspend.target` 或关掉自动锁屏 |
| `rmtfs.service` 失败 | Fedora 给 Qualcomm 笔记本的 modem 文件服务；本机没有 modem 支持，而且 initramfs 的 fail-closed 把除根分区外的块设备都设成只读，它以读写方式打开 modemst1/2、fsg、fsc 必失败。已加 drop-in 默认跳过（`/etc/liuqin-rmtfs-enabled` 可重新启用），不再在开机时留红色 unit |
| `liuqin-ssc-sample-gate.service` 失败 | 没跑 provision 时 registry 和传感器校准不在，SSC 里没有加速度计，gate 按设计失败。已加条件：registry 不在时**跳过**（不是失败）；`sudo liuqin-provision` + 重启后回来 |
| `liuqin-rescue on` 显示 enabled 但 PuTTY 超时 | NetworkManager 会接管 `usb0`，从我们自己的 `udhcpd` 拿到 192.168.7.10 的租约后把 192.168.7.2 换掉，监听还在、地址没了，主机侧就是超时。已把 `usb0` 设成 unmanaged（`/etc/NetworkManager/conf.d/99-liuqin-usb-rescue.conf`），并把接口挂进 firewalld 的 trusted zone |
| 刷完机无法把文件送进平板 | `provision-liuqin-from-persist.sh` 已随 `liuqin-device` 装成 `/usr/local/sbin/liuqin-provision`，设备上直接 `sudo liuqin-provision`，不需要从刷机主机拷 |
| 登录时一条红字 `grub-boot-success.service` | Fedora 的 grub2 有个用户级单元，每会话给 grubenv 打 boot_success；本机没有 GRUB（ABL 直启，根里没有 `/boot`），它必然失败。已用 drop-in 按 `grubenv` 是否存在跳过 |
| 会话日志里 `org_kde_powerdevil` 打不开 `/dev/i2c-*`（EACCES） | Plasma 的电源面板用 DDC/CI 探测外接显示器，普通用户没有 i2c 设备权限。只影响外接屏亮度探测，不影响内置屏，暂不处理 |
| 无 `/etc/fstab` | 根由 initramfs 挂好，systemd 不需要 fstab；确认没有服务因此报错 |
| 内核升代 | 现在跟主线 7.3；Fedora 45 自带的也是 7.3.6，同代 |

## 文档

| 文档 | 内容 |
|---|---|
| [`FEDORA.zh-CN.md`](FEDORA.zh-CN.md) | 换发行版的来龙去脉、五个阶段、还没确认的事 |
| [`BUILD.zh-CN.md`](BUILD.zh-CN.md) | 从 ISO 到可刷产物 |
| [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) | 刷机、更新、回滚 |
| [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md) | initramfs 救援 shell、救援 boot.img 的生成 |
| [`archive/`](archive/) | 历史记录，不再维护 |
