# 状态（2026-12-07，Fedora 线）

这条分支把平板从 Ubuntu + GNOME 换成 Fedora 45 KDE Plasma Mobile。下面是
**已经验证的**和**还没验证的**，不把 CI 绿当成设备可用。会变的数字（内核版本、
镜像哈希、文件/包数）不写死，以 `fedora-report.txt` 和 CI 日志现场查；下面出现的
提交号和日期是本文写作时的快照。

## 一句话现状

- 设备：Fedora 45 KDE Plasma Mobile 单系统，根在 `userdata` 的 ext4
  （`LABEL=LIUQIN_ROOT`），从 `boot_a` 直接启动，没有 Android。
- 内核：kernel-ark 的 `liuqin-fedora`，基座是官方 `fedora-7.3`（7.3.6 +
  Fedora 补丁），设备提交按 `liuqin-migration.md` 拆成逻辑序列。本文写作时
  kernel-ark HEAD 是 `63487982dfc2`（2026-11-30），CI 绿。
- 集成仓：`liuqin-installer-fedora`，本文写作时 HEAD 是 `b25e6cb`（2026-11-30），
  `Fedora rootfs` 工作流最近一次也绿。
- 真机最后一次验证是 **2026-11-29**（kernel-ark 内核第一次启动）。11-30 之后
  的内核（音频 TDM、dwc3 断言）和集成仓改动（`boot.7z` 布局、stage-1 USB
  角色）**还没有上机**。

## 内核线：从设备 fork 换到 kernel-ark

内核仓从 `linux-sm8450-liuqin`（`liuqin-7.3`，7.3.0 + 设备补丁）换成
kernel-ark 的 `liuqin-fedora`（`fedora-7.3` 快照，7.3.6 + Fedora 补丁）。
对这条线的影响：

- 设备选项和模块裁剪改由内核仓 `redhat/configs` 的 Fedora 配置层生成，集成仓
  不再带任何配置碎片；
- 触控驱动改成内建：它读 `saved_command_line` 选固件，这个符号不导出给模块；
- 喇叭功放 CS35L41 重新编进内核（Fedora 的 aarch64 配置默认把它关掉）；
- zram 保留，Fedora 的 root 用它做 swap；
- 模块数从旧 fork 的 756 增到约 1,890（Fedora 配置 + 设备驱动），具体以
  `kernel-modules/modules.manifest` 为准。

主线仍以 `linux-sm8450-liuqin` 的 `linux` remote 为参考（当前 `v7.4-rc6`）。
主线已合入的改动按 backport 吸收；`fedora-7.3` 是运行基座，不直接跳到 7.4。

## 2026-11-29：kernel-ark 内核第一次上机

刷 `boot_a` + `userdata` 后能进系统、能建用户，根、桌面、准入都过了。同时暴露
三个问题，原因都在"内核配置/启动串照搬了 Fedora 默认值"这一侧，已修：

| 现象 | 原因 | 修在哪 |
|---|---|---|
| 开机控制台字号很小，第一屏只占屏幕一角 | Fedora 不编译额外字体，earlycon/fbcon 用 8x16（309 ppi 下约 1.3 mm 高）；启动串还被删成 `console=tty0 rootwait panic=15`，没有 `earlycon=simplefb` | kernel-ark 补 `CONFIG_FONTS`/`CONFIG_FONT_8x16`/`CONFIG_FONT_TER16x32`；集成仓把 `device/native-bootargs.txt` 恢复成板级 DTS 那一串 |
| 开机有红色报错（systemd 单元失败） | 同一处启动串丢了 `qcom_q6v5_pas.slpi_auto_boot=0`（这个参数在 kernel-ark 里存在），SLPI 在用户态就绪前被自动拉起 | 启动串恢复；`liuqin-slpi` 仍按原逻辑接管 |
| `sudo liuqin-rescue on` 报 `Rescue is not listening` | initramfs 没有模块树，而 Fedora 把 gadget 栈全编成模块，stage 1 建不出 `usb0`；旧内核上这些是内建的 | kernel-ark 把 `USB_GADGET`/`USB_CONFIGFS`/`USB_DWC3`/`USB_DWC3_QCOM`、Femto v2 HS PHY、QMP combo PHY、eUSB2 repeater、`TYPEC` 改成内建；`liuqin-usb-rescue` 加兜底和显式报错 |

红色报错的具体单元还没逐条抄下来；复测时 `systemctl --failed` 和
`journalctl -b -p err` 一起看。这三处修都要重出 boot.img，只刷 rootfs 没用。

## 已经在 CI 上跑通的

| 项 | 现状 |
|---|---|
| 取自 Live ISO 的根 | Fedora 45 KDE Mobile，ext4（ISO 里那层是 EROFS，解开就是根）；文件/包数见 `fedora-report.txt` |
| 内核包 | `kernel-liuqin` RPM 装进树，Fedora 自带内核和 `/boot` 清掉；模块数约 1,890 |
| 根整理 | marker、`machine-id` 清空、SELinux permissive，`native-root.hashes` 已生成 |
| 桌面 | `plasma-mobile 6.8.1`、`plasma-workspace 6.8.1`、`plasma-setup 6.8.1`、登录管理器 `plasmalogin` |
| 传感器用户态 | `hexagonrpcd`（2 份补丁）、`libssc`、`iio-sensor-proxy` 3.9（8 份补丁）打成 `liuqin-sensors`；Fedora 的 `iio-sensor-proxy` 包继续装着，用 drop-in 把 `ExecStart` 指到我们这份，随 `liuqin-slpi` 一起启用 |
| 产物打包 | `boot.7z`（boot.img + `kernel-liuqin` RPM）、`rootfs.7z`（rootfs.simg）各自单文件直传；RPM、校验和、报告、清单走 `liuqin-files-<sha>` |
| 镜像 | boot.img 补零到 192 MiB；ext4 按树大小 + 余量生成，卷标 `LIUQIN_ROOT`，具体大小见 CI 日志 |
| 准入 | boot.img 里钉的 `EXPECTED_RELEASE` 与根里的 `kernel.release` 一致才挂根 |

## 真机上已经验证的

| 项 | 结果 |
|---|---|
| 启动（2026-11-27） | 刷 `boot_a` + `userdata` 后进到 **plasma-setup** 的建用户界面，准入、initramfs、systemd、显示都过了 |
| 根分区 | `resize2fs /dev/disk/by-partlabel/userdata` 正常 |
| 包管理 | `dnf upgrade` 可用（Fedora 仓库能连上、能装） |
| Wi-Fi | 没跑 `liuqin-provision` 就已经可用 |
| kernel-ark 内核（2026-11-29） | 能进系统、能建用户；控制台字号、SLPI、USB 救援三处已修，待重刷复测 |

## 传感器：已在真机上跑通（2026-11-28）

`provision` 之后**必须重启一次**：DSP 的传感器列表是开机那一刻按 registry 建的，
provision 是之后才把 206 个文件写进 `/var/lib/liuqin-sensors/registry` 的。不重启
`ssccli` 只会得到 `Unable to initialize ... UNKNOWN`，代理也就起不来。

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
换内核后要复测，重点看 `liuqin-slpi` 和 `hexagonrpcd` 是否照常起。

Wi-Fi 能用但不代表地址是稳定的。接口名是 `wlp1s0`（systemd 的可预测命名），
persist 里的文件写的却是 `wlan0=...`。**MAC 重启后不变（2026-11-27 已确认）**，
所以地址这套可以往后放——路由器看到的是同一台设备，静态 DHCP、租约、MAC 白名单
都稳定；只是和机身上印的不一致，没有实际影响。等真正需要（比如要设备树里写死
地址）再回来做。

## 还没验证的

| 项 | 状态 | 说明 |
|---|---|---|
| 音频 | 未验证 | 拓扑、UCM2、CS35L41 都已齐；11-30 内核又补了 TDM 参数，等这批第一次真正验 |
| 显示 / 触控 | 显示已验证 | 11-27 进到 plasma-setup；触控驱动改成内建后要复测 |
| Wi-Fi / 蓝牙 | Wi-Fi 已验证 | 没跑 provision 就能用；蓝牙地址来自 persist，还未单独验 |
| 传感器 | 已验证（11-28） | 换内核后要复测 |
| 电源键 / 指纹 / 相机 | 未验证 | 按 [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) 第 4.7 节逐项看 |
| USB 救援（stage 1 认领角色） | 未验证 | `e68b946` 改成直接写 dwc3 debugfs；要在救援 boot 上看 `usb0` 和 telnet |
| 首次设置 | 已验证 | 11-27 进到 plasma-setup 建用户 |

## 已知问题 / 待办

| 项 | 现状 |
|---|---|
| 待上机的一批 | 11-30 的 `e68b946`（stage-1 USB 角色）、`7161241`/`b25e6cb`（产物布局）、kernel-ark 的音频 TDM 与 dwc3 断言；CI 绿，设备未刷 |
| 设备载荷 | 固件、WLAN 板数据、UCM2 打成 `liuqin-device`；`hexagonrpcd`、`libssc`、打过补丁的 `iio-sensor-proxy` 打成 `liuqin-sensors`。电源键、指纹、相机还没逐项验 |
| SELinux | 先 permissive；策略和标签没打全之前不收紧 |
| 自动锁屏后触摸失效 | 开着自动锁屏、长时间无操作后熄屏，再唤醒时系统活着但触摸没有事件。**关闭自动锁屏后不再触发**，属于体验问题，暂不阻塞；根因未定位（怀疑挂起/恢复时触摸驱动的恢复顺序，见驱动里 `nvt_ts_resume` 对面板就绪的依赖） |
| `rmtfs.service` 失败 | Fedora 给 Qualcomm 笔记本的 modem 文件服务；本机没有 modem 支持，initramfs 的 fail-closed 又把除根分区外的块设备设成只读，它打开 modemst1/2、fsg、fsc 必失败。已加 drop-in 默认跳过（`/etc/liuqin-rmtfs-enabled` 可重新启用） |
| `liuqin-ssc-sample-gate.service` 失败 | 没跑 provision 时 registry 和传感器校准不在，gate 按设计失败。已加条件：registry 不在时**跳过**（不是失败）；`sudo liuqin-provision` + 重启后回来 |
| `liuqin-rescue on` 显示 enabled 但 PuTTY 超时 | NetworkManager 会接管 `usb0`，从我们的 `udhcpd` 拿到 192.168.7.10 的租约后把 192.168.7.2 换掉，监听还在、地址没了，主机侧就是超时。已把 `usb0` 设成 unmanaged，并挂进 firewalld 的 `trusted` zone |
| 登录时一条红字 `grub-boot-success.service` | Fedora 的 grub2 有个用户级单元，每会话给 grubenv 打 boot_success；本机没有 GRUB，它必然失败。已用 drop-in 按 `grubenv` 是否存在跳过 |
| 会话日志里 `org_kde_powerdevil` 打不开 `/dev/i2c-*`（EACCES） | Plasma 的电源面板用 DDC/CI 探测外接显示器，普通用户没有 i2c 设备权限。只影响外接屏亮度探测，不影响内置屏，暂不处理 |
| 无 `/etc/fstab` | 根由 initramfs 挂好，systemd 不需要 fstab；确认没有服务因此报错 |
| 内核升代 | 当前跟 kernel-ark `fedora-7.3`（7.3.6）；Fedora 45 自带的也是 7.3.6，同代。主线 7.4 只作为 backport 来源 |

## 文档

| 文档 | 内容 |
|---|---|
| [`FEDORA.zh-CN.md`](FEDORA.zh-CN.md) | 换发行版的决策、分支划分、传感器栈映射 |
| [`BUILD.zh-CN.md`](BUILD.zh-CN.md) | 从 ISO 到可刷产物 |
| [`INSTALL.zh-CN.md`](INSTALL.zh-CN.md) | 刷机、更新、回滚 |
| [`RESCUE.zh-CN.md`](RESCUE.zh-CN.md) | initramfs 救援 shell、救援 boot.img 的生成 |
| [`AUDIT-fedora.zh-CN.md`](AUDIT-fedora.zh-CN.md) | 每个文件、每处改动的依据 |
| [`archive/`](archive/) | 历史记录，不再维护 |
