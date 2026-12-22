# 启动日志判读（liuqin 7.4）

本页记录 2026-12-22 在
`kernel-liuqin-7.4.0-liuqin.gab9ceb259714` 上按
`journalctl -b -p err`、`journalctl -k -b -p warning` 和 UFS debugfs
得到的启动日志。目的不是把每条日志都修掉，而是区分会自愈的噪声、已确认的
观察项和需要继续处理的信号。

## 本轮修改消除的日志

| 日志 | 原因 | 处理 |
|---|---|---|
| `systemd-modules-load` 报 `Module snd-seq not found`、`Failed to insert module 'snd_soc_wcd938x'` | 内核没有 `CONFIG_SND_SEQUENCER`，而 Fedora 的 `dist-alsa.conf` 在加载 `snd-pcm` 时强制加载 `snd-seq`；首次加载失败后重试成功 | 在 `liuqin-fedora.config` 增加 `CONFIG_SND_SEQUENCER=m`，CI 断言该配置和 `snd-seq.ko` 存在 |
| `qcom_q6v5_pas ... start timed out`、`remoteproc remoteproc2: can't start rproc cdsp: -110` | CDSP 由相机/FastRPC 计算使用，当前不在支持范围，启动等待 5 秒后超时 | `&remoteproc_cdsp` 设为 `disabled`；固件文件保留，以后做相机时再恢复 |
| `Failed to set sysctl parameter 'kernel.hung_task_panic=1'` | 内核没有 `CONFIG_DETECT_HUNG_TASK`，启动参数无法映射为 sysctl | 从 DTS、`native-bootargs.txt` 和 `build-bootimg.sh` 删除 `hung_task_panic=1`；hung task 检测保持关闭 |
| `OF: .../liuqin-abl-overlay-sink: could not get #gpio-cells for /liuqin-abl-overlay-sink` | ABL overlay 注入的节点把 sink 当 GPIO provider，但 sink 只提供了 `#clock-cells` | `abl-symbols.py` 给 sink 补 `#gpio-cells = <2>` |
| `akonadi_*` 反复 `SIGSEGV`、`akonadi_control.service` 超时、`drkonqi-coredump-processor` 运行超时 | 用户态 KDE PIM/Akonadi 崩溃链，与内核或 UFS 无直接关系 | 屏蔽 `akonadi_control.service` 和 `app-org.kde.kalendarac@autostart.service`，开机不再启动 Akonadi；KMail 包保留但不自动运行 |
| `Unknown kernel command line parameters "softlockup_panic=1"` | 内核没有 `CONFIG_SOFTLOCKUP_DETECTOR`，该启动参数无法被识别 | 从 DTS、`native-bootargs.txt` 和 `build-bootimg.sh` 删除 `softlockup_panic=1` |

## 保留观察的已知日志

### UFS UIC 链路错误

`ufshcd_check_errors` 中的 `saved_err 0x4` 是 `UIC_ERROR`：

- `saved_uic_err 0x4`：`DL_TCx_REPLAY_ERROR`；
- `saved_uic_err 0x2`：`DL_NAC_RECEIVED_ERROR`。

驱动会执行 host reset/restore 并打印 `host_regs`、`UFS_DBG_RD_*`、`TSTBUS_*`
等完整转储，所以日志会突然变长。2026-12-22 这次启动累计 32 次
`ufshcd_check_errors`，检查时统计为 PA 9、DL 42、Host Reset 14、LU Reset 15；
更早的 boot 记录在同一内核下为 1–206 次不等。较早的采样中没有 EXT4、I/O
错误或只读重挂载；在 2026-12-22 晚连续的 UFS 失败和强制断电之后，根文件
系统出现了下面的目录 checksum 损坏。

**出现时间与触发条件。** 据实机观察，刷入 7.4 rootfs 后、执行首次
`resize2fs` 和 `liuqin-provision` 之前没有 UFS 报错；执行后开始出现，并在此后
的多个启动中持续。因此不能把这批错误直接当作与扩根无关的硬件老化，也不能只
凭日志把它归结为“UFS 链路质量问题”。错误本身仍是 PA/DL 链路层错误；
负载、gear/clock 切换、自动 Hibern8、PHY 参数和 warm reboot 都可能让它暴露，
当前未确定是硬件、PHY/DT 还是 7.4 驱动问题。

`liuqin-provision` 只读挂载 persist，并在根里写 MAC、蓝牙地址、喇叭校准和
传感器 registry 等文件，不改 UFS 控制器、PHY、时钟或分区表。`resize2fs`
在线扩根则会新增块组并安排 ext4 在后台清零新块组的 inode table
（`ext4lazyinit`）；初始 rootfs 用 `lazy_itable_init=0` 创建，扩根前没有这个
后台 I/O。这个新增的 I/O 与“扩根后才开始报错”的时间线吻合，但尚未验证为
触发原因，也不能排除 7.4 基线与旧内核之间的 UFS 差异。

需要先确认：

1. 报错的 boot 中 `ext4lazyinit` 是否仍在运行：
   `ps -eo pid,comm | grep '[e]xt4lazyinit'`；
2. 首次 `ufshcd_check_errors` 是在运行 `resize2fs` 的同一个 boot，还是下一次
   warm boot；
3. 不扩根、只运行 `liuqin-provision` 时是否也报错。

确认前不改 UFS 驱动。当前风险是偶发的 I/O 抖动；如果 `Host Resets`/`Data Link
Layer errors` 持续增长，或出现 fatal error、SCSI abort、`EXT4-fs error`、
`I/O error`、`remount read-only`，则升级为可用性和数据完整性风险。曾测试的
reset 顺序实验已回退，见下文。
日常仍以观察以下统计和文件系统错误为主：

```sh
cat /sys/kernel/debug/ufshcd/*/stats
journalctl -k -b --no-pager | grep -E 'ufshcd_check_errors|EXT4-fs (error|warning)|I/O error|remount.*read-only|SCSI error'
```

### 根文件系统目录 checksum 损坏

2026-12-22 晚，在多次 UFS 链路失败并长按电源强制断电之后，根文件系统开始
反复出现：

```text
EXT4-fs error (device sda36): htree_dirblock_to_tree: Directory block failed checksum
EXT4-fs error (device sda36): __ext4_find_entry: inode #260171: checksumming directory block 0
```

同错误在多个 boot 中重复出现，涉及 inode #260171、#260176、#260178、#260192、
#260200，说明坏目录块已经落盘，普通重启不能修复。当前救援 initramfs 只有
BusyBox，没有完整的 `e2fsck`；需要在根文件系统未挂载的环境中离线修复，或直接
重刷干净的 `rootfs.simg`（需要保留数据时先备份）。不要在根仍挂载时运行
`e2fsck`，也不要用反复强制断电处理 UFS 卡死。

### UFS reset 顺序实验（已回退）

`liuqin-7.4-test` 曾试验把 `ufs_qcom_host_reset()` 从
`ufs_qcom_power_up_sequence()` 移到 `ufs_qcom_device_reset()` 的开头：每次
device reset 前先 reset host，避免 host 仍在发送 flow-control/dummy 符号时
复位设备。依据是 Qualcomm 2023 年报告的 SM8350/SM8450/SM8550 重启测试中
`UECPA 0x80000002` / `UECDL 0x80004000` 的 lane 0 PHY error。

实机测试中多次 KDE warm reboot 仍出现 `ufshcd_check_errors`（约 16–22s），
测试期间还发生了一次系统卡死和上述 ext4 目录 checksum 损坏。无法证明该实验
有收益，已回退；若以后重新尝试，应使用独立的 vops 回调，而不是在
`device_reset` 的语义里顺带 reset host。

### 首次启动后的默认冷关机

`liuqin-init` 在扩根和导入 persist 数据后先 `sync`，等待 5 秒再默认执行
`poweroff`，不再自动 warm reboot；请在关机完成后重新开机。`--no-shutdown`
（旧的 `--no-reboot` 仍兼容）停留在当前系统，`--reboot` 可显式测试 warm reboot。
这是针对“扩根后 warm reboot 曾使下一次启动进入持续 UFS 错误”的规避措施。
它只覆盖 warm reboot 这条路径；是否也能避免扩根后的 `ext4lazyinit` 相关错误
仍未验证。

### 音频与 SoundWire 早期探测

- `qcom-apm gprsvc:service:2:1: CMD timeout for [1001021] opcode` 是
  `APM_CMD_GET_SPF_STATE` 在 ADSP 尚未就绪时的 5 秒超时；probe 最终返回成功，
  音频正常。
- 启动早期的 `qcom-soundwire ... returned -517` 是正常的 `EPROBE_DEFER`。
- `qcom-soundwire 3210000.soundwire: din-ports (0) mismatch with controller (1)`
  是 `swr1` 的 DTS 配置与控制器上报值不一致；驱动会采用 DTS 值，音频正常。
- `qcom_swrm_irq_handler: SWR bus clsh detected` 是总线冲突中断；本次启动观察到
  一次，音频仍正常，先继续观察。
- `wcd938x_codec ... missing qcom,mbhc-buttons-vthreshold-microvolt entry`、
  `va_macro ... qcom,dmic-sample-rate dt entry missing` 是可选 DTS 属性缺省，
  当前不影响已验证的音频功能。
- `/usr/sbin/alsactl: ... Operation not permitted` 是启动时 `alsa-restore` 尝试恢复
  只读的 CS35L41 DSP 保护控制项；不是硬件或内核故障。

### QRTR 服务广播

`failed to announce new service` 来自 `net/qrtr/ns.c` 的 QRTR name service，
出现在启动早期服务注册阶段；目前没有发现它影响传感器、音频或网络功能。

### KDE powerdevil 的 i2c 权限

`org_kde_powerdevil[...]: Open failed for /dev/i2c-* errno=EACCES` 是 KDE 以普通用户
访问 `/dev/i2c-*`（root:root 0600）失败后重试的日志，不是内核问题。桌面功能不受
影响，本轮不加 udev 权限规则。

### 其他已确认的启动提示

- `qcom_pmic_glink pmic-glink: Failed to create device link ...` 属于可忽略的
  设备链接创建失败。
- `qcom_battmgr ... unknown property 0x6` 是 PMIC GLINK 电池属性不识别，电池
  功能仍可用。
- `qcom-smem ... Found an unknown type of DRAM info struct` 只说明 SMEM 中有未识别的
  DRAM 信息结构。
- `cs35l41 ... TDM mask 0xf names more slots than the codec receive channels`
  是 TDM 槽位数提示，当前已验证音频正常。

## 快速检查

```sh
# 本轮修复结果
modinfo snd-seq
systemctl status systemd-modules-load.service --no-pager
grep -E 'initcall_debug|ignore_loglevel|hung_task_panic|softlockup_panic' /proc/cmdline
ls /sys/class/remoteproc/

# Akonadi / KMail 不应被自动启动
systemctl --failed --no-pager
pgrep -a akonadi
ls -l /etc/systemd/user/akonadi_control.service \
      /etc/systemd/user/app-org.kde.kalendarac@autostart.service
# 以下 user 命令以 pad 用户运行
sudo -u pad XDG_RUNTIME_DIR=/run/user/1000 \
  systemctl --user is-enabled akonadi_control.service 2>&1
sudo -u pad XDG_RUNTIME_DIR=/run/user/1000 \
  systemctl --user list-unit-files | grep -E 'akonadi|kalendarac'

# 只看当前启动中非 UFS 转储的错误
journalctl -b -p err --no-pager -o short-monotonic \
  | grep -vE 'UFS_UFS_DBG_RD|UFS_DBG_RD|TSTBUS_|UFS_TEST_BUS|host_regs:|HCI Vendor|No record of|_CNT=|UFS Host state=|outstanding reqs|saved_err=|saved_uic_err=|Device power mode=|PM in progress=|Auto BKOPS=|Clk gate=|last_hibern8_exit|error handling flags=|hba->ufs_version=|quirks=|UFS dev info:|clk: (core_clk|ref_clk)|pa_err\[|dl_err\[|dev_reset\[|host_reset\[|total cnt='

# 扩根与 UFS 首次报错的先后（boot 序号按本机情况调整）
for b in -5 -4 -3 -2 -1 0; do
  printf '== boot %s ==\n' "$b"
  journalctl -k -b "$b" --no-pager -o short-monotonic 2>/dev/null \
    | grep -E 'EXT4-fs.*resiz|ufshcd_check_errors' | head -20
done

# 扩根后的后台 inode table 清零是否还在进行
ps -eo pid,comm | grep '[e]xt4lazyinit'
```
