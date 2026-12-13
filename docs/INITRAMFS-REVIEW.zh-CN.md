# initramfs 全面审查（2026-12-12）

范围：

- `initramfs/init`（1045 行）
- `initramfs/etc/issue`
- `initramfs/etc/mdev.conf`
- `tools/lib/build-initramfs.sh`
- `tools/build-liuqin-fedora-boot.sh`

目标：逐段说明用途，找出会影响启动、持久根、数据安全或恢复通道的问题。

## 0. 结论

启动链本身是成立的：7.4 test kernel 能启动、识别 UFS、拉起 USB rescue、
完成 stage 1，并因为 rootfs release 不匹配而正确进入 rescue shell。

审查发现 **2 个真实 bug 和几处可以立即消除的风险**，已修：

1. `bt_firmware_names` 未定义，导致 Bluetooth 固件实际没有进入 initramfs；
2. 只检查了 rootfs 的 release，没有检查 **运行中 kernel** 的 release，
   可能让“Image 与 initramfs 来自不同构建”的 boot.img 通过；
3. Ubuntu stage 2、rootfs BusyBox killall、10 秒硬编码、caller 里过早的
   slot mark 都已清理/修正。

只剩 1 个窄窗口：slot 成功标记仍发生在 `exec switch_root` 之前。

## 1. 启动流程与各段用途

### 1.1 入口与环境（1-30 行）

`#!/bin/busybox sh`，固定 `BB=/bin/busybox`，固定 `PATH`。目的：

- 不依赖持久根里的 busybox/命令；
- 在持久根被验证前，所有判断都用 initramfs 里的静态 BusyBox；
- `LIUQIN_INIT_STORAGE_TEST_ONLY` 只给宿主机 mutation test 使用。

### 1.2 storage_mode（32-57 行）

`/etc/liuqin-storage-mode` 只能是 `readonly` 或 `persistent`：

- `readonly`：开发镜像，RAM root，不碰 UFS；
- `persistent`：Fedora 持久根；
- 文件缺失/模式不对：强制 `readonly`，不把损坏的配置当成可写根。

`LIUQIN_ROOT_PROFILE=fedora`：这条分支只支持 Fedora 根。

### 1.3 slot_suffix 解析（59-86 行）

`slot_from_cmdline` 接受：

- `androidboot.slot_suffix=_a/_b`
- `slot_suffix=_a/_b`

要求只出现一个、值只能是 `_a/_b`、两种拼写必须一致。用于后面标记
A/B slot 成功；解析失败就拒绝持久根 handoff。

### 1.4 UFS 只读基线（669-714 行）

启动后先挂 proc/sys/dev，`mdev -s`，然后循环最多 10 次：

- 找到 `/dev/sd*`；
- 对每个节点 `blockdev --setro`；
- 之后 `storage_lock_all` 再验证每个节点确实 `getro=1`，并检查节点集合
  没有变化。

这是“先全盘只读，再按需打开 root 分区”的基础。UFS 不安全时 telnet 不启动。

### 1.5 root 定位与身份（149-265 行）

`storage_resolve_target`：

- 只接受 `sda[0-9]*`；
- 优先 `PARTNAME=linux_root`，否则 `userdata`；
- 要求恰好一个候选；
- 用 `LABEL=LIUQIN_ROOT` 交叉验证。

`storage_identity_ok` 还要求：

- `sda` 逻辑块大小 4096；
- root 分区至少 16 GiB；
- `sda` 和 root 节点不是符号链接/未被 mount；
- split layout 时解析可选 `linux_home`。

目的：容量变体移动 GPT 时仍按名字找根，不按固定分区号；歧义时 fail closed。

### 1.6 root 准入（267-311 行）

`storage_root_ok` 检查四件事：

1. `etc/liuqin-native-root` 标记，644 root:root，内容 `liuqin-native-root-v1`；
2. `/usr/lib/systemd/systemd` 存在、755 root:root；
3. `/etc/os-release` 含 `ID=fedora`；
4. boot.img 的 `/etc/liuqin-expected-release` 与 root 的
   `/usr/share/liuqin/kernel.release` 一致，且
   `/usr/lib/modules/<release>/modules.dep` 存在。

第 4 项不是硬性拒绝。不一致（或运行内核、root release、modules.dep 任一
不匹配）时只置 `storage_release_mismatch=1`：根仍然挂载，init 进入
`storage_test_stop_before_switch()`，启动 stage-1 telnet、**不**
`switch_root`、也不标记 slot；匹配时才正常切换根。这样 boot.img 和
rootfs 分开刷错版本时仍能进 rescue shell，而不是只得到黑屏或一句拒绝。

### 1.7 RO 验证 → RW 打开（464-581 行）

流程：

1. `mount -o ro,noload` 只读探测；
2. 跑 `storage_root_ok`；
3. 卸载；
4. 记录 UFS 节点快照；
5. 只把 `sda` 和 root 分区 `setrw`，home 可选；
6. 其他所有 `/dev/sd*` 重新 `setro`；
7. 再检查快照；
8. `mount -o rw,noatime`；
9. 再跑一次 `storage_root_ok` 和快照检查。

目的：保证从只读到可写之间，设备集合和只读状态没有变化。

### 1.8 失败回滚（430-462 行）

`storage_abort`：

- 卸载 `/newroot` 和 probe mount；
- 对所有 `/dev/sd*` 重新 `setro`；
- 再次验证快照；
- 只有全部成功才允许启动 RAM rescue/telnet。

如果回滚失败，`storage_fallback_safe=false`，不暴露 rescue。

### 1.9 switch_root（595-650 行）

- 最后再检查一次 UFS 状态；
- 标记当前 slot 成功（在所有 move 之前，见 1.10）；
- 把 `/proc /sys /dev` move 到新根；
- 用 `/run/telnetd.pid`、`/run/udhcpd.pid` kill stage-1 daemon；
- 再检查一次新根 `/dev` 的 UFS 状态；
- `exec "$BB" switch_root ...`。

`exec` 失败会让 PID 1 退出并 panic，不会退回一个“半可写”的 RAM shell。

### 1.10 slot 成功标记（610-629、631-689 行）

`storage_switch_persistent_root()` 在**第一次 UFS 快照通过之后、任何 mount
move 之前**调用 `storage_mark_slot_success()`：

- 从 cmdline 取 slot；
- `/bin/liuqin-mark-slot-successful --check/--mark`；
- 失败则 abort，不 handoff。

helper 只改当前 slot 的 GPT attributes，不选 slot；有严格的磁盘大小、GPT
CRC、boot_a/boot_b 范围校验。标记仍然发生在 `exec switch_root` 之前；如果
mark 之后 move/exec 失败，slot 已被标成功，这是剩余的窄窗口。

### 1.11 USB rescue（750-956 行）

- 创建 configfs NCM/ECM gadget；
- 如果 UDC 没出现，通过 debugfs `mode` 或 usb_role 强制 peripheral；
- 绑定 UDC，等待 usb0；
- 配置 192.168.7.2/24，启动 udhcpd；
- `telnetd -b 192.168.7.2:2323 -l /bin/sh`。

安全边界：

- 只有 `ufs_safe=true` 才启动；
- 只在 USB gadget 上，不是 Wi-Fi/以太网；
- **没有认证**，这是开发 rescue 的设计取舍，`/etc/issue` 也明确写了。

### 1.12 charger mode（716-748 行）

`androidboot.mode=charger` 时：

- 要求 `/etc/liuqin-charger-mode` 精确 644 root:root、8 字节、内容 `hold-v1`；
- 要求三个 helper 可执行；
- 进入低功耗充电状态机，不打开 gadget、不挂 root、不标记 slot。

marker 不完整就拒绝正常启动并保持 PID 1 存活，避免“充电唤醒 → 桌面耗电 →
重启”的循环。

### 1.13 stage 2 已移除

旧的 Ubuntu Base squashfs + overlay stage 2 已从 init 和
`build-initramfs.sh` 删除。Fedora initramfs 现在强制 `ROOTFS=none`；
persistent root 只来自 UFS，失败后进入本地 emergency shell，不再尝试
嵌入的发行版。

## 2. 发现的问题

| 严重度 | 问题 | 影响 | 状态 |
|---|---|---|---|
| **高** | `build-initramfs.sh` 使用未定义的 `bt_firmware_names` | `printf ... | while` 管道掩盖了 unset 错误，构建成功但没有复制任何 QCA Bluetooth 固件 | **已修** |
| **中** | 只检查 rootfs release，不检查运行中 kernel release | Image 和 initramfs 来自不同构建时，rootfs 检查仍可能通过，模块与运行内核不匹配 | **已修** |
| 中 | slot 成功标记仍在 `exec switch_root` 之前 | mark 后如果 move/exec 失败，slot 已被认为成功，ABL 可能不再回退 | 已把 mark 移到所有 move 之前，窗口缩小；仍未完全消除 |
| 低 | UFS 枚举硬编码 10 秒 | 极慢 UFS 初始化会 fail closed 进不了 root | 已改为可配置，默认 30 秒，分区可见即提前结束 |
| 低 | switch_root 的 killall 依赖 rootfs BusyBox | rootfs 缺少 `/usr/local/bin/busybox` 时 daemon 可能残留 | 已改为 `telnetd -F` 记录 PID，按 `/run/*.pid` kill |
| 低 | slot helper 硬编码 `/dev/sde`、GPT 几何 | 换容量/分区布局会拒绝；这是 fail closed，不是静默写错 | 设计选择 |

## 3. 已应用的修复

### 3.1 Bluetooth 固件列表

`build-initramfs.sh` 现在：

```sh
bt_firmware_names=$(cd "$bt_firmware_dir" &&
    ls -1 | LC_ALL=C sort | grep -E "$bt_firmware_pattern" || true)
[ -n "$bt_firmware_names" ] || error
```

并用 `for` 循环复制，每个 `cp` 失败都会终止构建；不再用会吞掉错误的
`printf | while` 管道。

### 3.2 运行内核 release 检查

`storage_root_ok()` 增加：

```sh
storage_running_release=$(cat /proc/sys/kernel/osrelease)
[ "$storage_running_release" = "$storage_expected_release" ] || reject
```

读不到 release 也按失败处理；宿主 mutation test 明确跳过这一项，因为测试
内核不是构建出来的内核。

### 3.3 其它构建硬化

- persistent 构建没有可用的静态编译器时，在编译 slot-success helper 前
  给出明确错误，而不是执行空命令；
- UFS 枚举超时改为 `LIUQIN_STORAGE_WAIT_ATTEMPTS`，默认 30 秒，磁盘和
  至少一个分区可见即提前结束；
- `telnetd -F` 记录 PID，switch_root 按 `/run/telnetd.pid` 和
  `/run/udhcpd.pid` 终止，不再依赖 rootfs BusyBox；
- slot 成功标记移入 `storage_switch_persistent_root()`，在第一次快照后、
  move 前执行；
- 删除 Ubuntu stage 2 和 squashfs/overlay 代码，`build-initramfs.sh`
  强制 `ROOTFS=none`；
- 所有修改都有 `sh -n` 语法检查。

## 4. 对当前 stage 1 进 rescue 的解释

这次不是 initramfs bug：

- boot.img：7.4 test kernel + expected release；
- rootfs：7.3.8 的 `kernel.release` 和 modules；
- `storage_root_ok` 正确拒绝。

解决方式是安装同一构建的 `kernel-liuqin` RPM（modules + release marker），
再刷匹配的 boot.img；不是改 initramfs 绕过检查。

## 5. 建议

1. 保留 release gate，不要为测试加 bypass；用匹配 RPM。
2. slot 成功标记仍有 exec 失败窗口；如果要彻底消除，需要在
   `switch_root` 成功后由持久根里的 systemd 服务标记，而不是 initramfs。
3. 给 `bt_firmware_names`、running-release、PID kill 和 UFS 等待加构建/
   宿主测试，防止回归。
4. 如果慢速 UFS 仍需更长等待，调大 `LIUQIN_STORAGE_WAIT_ATTEMPTS`，不要
   再写死循环次数。

## 6. 验证状态

- `sh -n initramfs/init` 通过；
- `sh -n tools/lib/build-initramfs.sh` 通过；
- BT 列表在本地 firmware pool 上匹配 84 个文件；
- 未重新构建 initramfs、未上机。

要 CI 使用这些修复，需要把集成仓的 `liuqin-installer-fedora` 分支也 push；
test workflow 是从 GitHub 上的该分支取 initramfs 工具的。
