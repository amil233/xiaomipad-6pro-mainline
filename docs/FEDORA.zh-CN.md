# 把平板换成 Fedora KDE Plasma Mobile

一句话：平板上的系统从 Ubuntu 26.04.1 + GNOME 换成 Fedora 45 的 KDE Plasma
Mobile，根文件系统仍然放在 `userdata` 的 ext4 上，启动方式不变。

> 这份文档记录换发行版时的决策和仍然成立的设计约束，写于 2026-11-27，后续
> 只做必要修订。**当前事实以 [`STATUS.zh-CN.md`](STATUS.zh-CN.md) 为准**；
> 这里不再重复"做到哪一步"。

这份文档写在这个分支（`liuqin-installer-fedora`）上。仓库里的
`INSTALL.zh-CN.md`、`BUILD.zh-CN.md`、`STATUS.zh-CN.md` 和 workflow 也都已经
换成 Fedora 线；Ubuntu 那条线在 `liuqin-install` 分支，不要拿那边的文档。

## 为什么要单独开两条分支

换发行版要动的东西不少：取根的方式、打包格式、桌面定制、安全模块。混在
Ubuntu 那条线上会把已经能用的文档和流程搅乱，也没法对比。所以：

| 仓库 | 分支 | 干什么 |
|---|---|---|
| 内核仓 kernel-ark | `liuqin-fedora` | 从官方 `fedora-7.3` 快照而来（7.3.6 + Fedora 补丁），设备提交和迁移记录在它的 `liuqin-migration.md` / `rebase-notes.txt` |
| 集成仓 `xiaomipad-6pro-mainline` | `liuqin-installer-fedora` | 取 Fedora 的根、把内核和设备文件打成 RPM、装配镜像、新的 workflow |

## 哪些东西不变

`boot.img` 的组成、initramfs（`initramfs/init`）、分区表（`boot_a` +
`userdata`）、`provision-liuqin-from-persist.sh`、`resize2fs`、以及把镜像打成单文件 7z
再上传的方式。

## 换成什么

| 现在（Ubuntu 线） | Fedora 线 |
|---|---|
| 根来自 Ubuntu ISO 里的 casper | 根来自 Fedora Live ISO 的 `LiveOS/squashfs.img`（Fedora 42 起实为 EROFS） |
| `dpkg-deb` 打 5 个 deb，chroot 里 `apt-get` + `dpkg -i` | `rpmbuild` 打 RPM，chroot 里 `dnf install` |
| 内核包是 `.deb` | 内核打成一个 `kernel-liuqin` RPM，同时放进 `boot.7z` |
| 桌面是 GNOME，定制在 Ubuntu 线 | 桌面是 Plasma Mobile；只保留 UCM2（`device/ucm2`） |
| 内核里只有 AppArmor，SELinux 没编进去 | 内核编上 SELinux，先用 permissive |
| 根是 ext4 | 还是 ext4（不用 btrfs） |

## 传感器栈怎么移植

平板上查过：Fedora 仓库里**没有** `hexagonrpc` 包；`iio-sensor-proxy` 是 3.9。
所以没有"直接用发行版的包"这条捷径，按移植走。

要搬的东西在 Ubuntu 线里已经齐了：

- 源码：`device/sensors/sources.manifest`（三个仓库，按 commit 固定）；
- 补丁：`device/sensors/patches/` 里两份 `hexagonrpcd` 补丁（SSC registry 版本
  兄弟文件、`sns_registry` 属性 shim）+ 八份 `iio-sensor-proxy` 补丁（预占位冷插、
  加速度/环境光轮询串行化、释放取消、可用性广播、冷插门、发现错误上报、关闭前
  静默回调）；
- ROM 侧配置：`device/sensors/rom`（已跟踪）。

Fedora 版由 `tools/build-liuqin-sensors-rpm.sh` 在 `fedora:45` 容器里取源码、
打同样的补丁、meson/ninja 编，产物打成 `liuqin-sensors` RPM，内容包括：

- `/usr/bin/hexagonrpcd`、`/usr/bin/ssccli`、`libssc`；
- 打过补丁的 `iio-sensor-proxy` 二进制（装在
  `/usr/libexec/liuqin-iio-sensor-proxy`，由 drop-in 改 `ExecStart`；单元、
  udev 规则、bus/polkit 策略仍由 Fedora 的包提供）。

传感器 ROM 数据（`sns_reg.conf`、`config/`、`sns_reg_version`）由
`tools/build-liuqin-fedora-rootfs.sh` 铺到
`/usr/share/qcom/sm8450/Xiaomi/liuqin/sensors/`，并把 `registry` 软链到
`/var/lib/liuqin-sensors/registry`（provision 从 persist 导入到这里）。

3.9 的补丁对齐以 `device/sensors/patches/` 为准；能省的补丁不要再搬。

## 准入检查

`initramfs/init` 在这条分支上只服务 Fedora：判据是根标记、systemd、模块与
`kernel.release` 一致、`/etc/os-release` 里 `ID=fedora`。版本比对取代了旧的
逐文件清单，正好承担"boot.img 与 rootfs 必须一起刷"这条规则。

## 仍然成立的设计约束

- Live ISO 里那个文件仍叫 `LiveOS/squashfs.img`，但从 Fedora 42 起是 EROFS。
  脚本按魔数判断格式，不按文件名；解开后没有 `LiveOS/rootfs.img` 就把打开的
  树当根。
- 这棵树里的 `boot/` 和 Fedora 自带内核用不上：我们从 `boot_a` 启动自己的
  内核，模块也由自己的包提供；装配时连同 Fedora 内核包一起删掉。
- 登录管理器是 **plasmalogin**（`plasma-login-manager` 的一部分），不是
  sddm、也不是 gdm；首次设置的向导是 `plasma-setup.service`。不能照搬 Ubuntu
  线的 `gnome-initial-setup` / `gdm` 那一套。
- 树里没有 `/etc/fstab`，`/home` 是空的；镜像不带人类账户，首次启动走
  plasma-setup。
- GitHub Actions 没有 Fedora 的 runner，也没有 aarch64 的 rpm 系环境，所以
  打包和装包都在 `fedora:45` 的 aarch64 容器里做（runner 本身就是 arm64，
  容器是原生执行）。统一走 `tools/fedora-container.sh`：它钉
  `--platform linux/arm64`，并在容器里再核对一次 `uname -m`。
- 内核 RPM 的安装脚本会尝试往 `/boot` 写东西，要绕开。
- 桌面定制只保留 UCM2（`device/ucm2`）；GNOME 那套（dconf、gnome-shell
  扩展、电源菜单）已从本分支删除。`device/fingerprint`、
  `device/gnome-control-center` 仍未接进 Fedora 构建。

## hexagonrpcd 的 -R 前缀到底映射什么（读 rpcd_builder.c 得到）

`construct_root_dir(prefix, dsp)` 把 guest 路径映射到宿主 `<prefix>/` 下：

| guest 看到 | 宿主实际路径 |
|---|---|
| `/vendor/etc/sensors/sns_reg_config` | `<prefix>/sensors/sns_reg.conf` |
| `/vendor/etc/sensors/config/` | `<prefix>/sensors/config/` |
| `/vendor/etc/acdbdata` | `<prefix>/acdbdata` |
| `/persist/sensors/registry/registry`（也挂在 `/mnt/vendor/...`） | `<prefix>/sensors/registry/` |
| `registry/../sns_reg_version`（补丁 0001） | `<prefix>/sensors/sns_reg_version` |
| `/sys/devices/soc0` | `<prefix>/socinfo/` |

所以 `-R /var/lib/liuqin-sensors` 时，目录必须是：

```
/var/lib/liuqin-sensors/sensors/registry/      registry 文件
/var/lib/liuqin-sensors/sensors/sns_reg.conf   缺了会报 Could not open .../sns_reg_config
/var/lib/liuqin-sensors/sensors/sns_reg_version
```

本机 compatible 是 `qcom,sm8475`，自动探测会拼出 `sm8475`，而树在 `sm8450`
下；所以服务单元里的 `-R` 必须写死，不能靠自动探测。

`device/sensors/rom` 里跟踪的就是这些 ROM 文件；装机时要从这里（或 persist）
补齐，不能只搬 registry。
