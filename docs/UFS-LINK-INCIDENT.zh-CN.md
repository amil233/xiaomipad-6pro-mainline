# UFS 链路错误与 PHY 恢复失败事故记录

**发生日期**：2026-12-23  
**内核**：`7.4.0-liuqin-g2c43924a97f6`（`liuqin-7.4-test`，v7.4 + 35 个设备补丁）  
**状态**：恢复路径已在实机验证修复但7.4内核liuqin实机存在非常不稳定的现象，原因不明（`kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7`）；
首个 DL TCx replay 的触发原因仍未定位，需单独调查。

## 概要

Xiaomi Pad 6 Pro（liuqin / SM8475）在活跃 I/O 过程中出现 UFS DL TCx replay。
错误处理尝试主机复位时，QMP PHY 反复校准超时（`-110`），重试后仍无法恢复，
控制器进入 `error`，根文件系统所有 I/O 失败，桌面卡死。系统内 `sudo reboot`
不能恢复，完整断电后冷启动正常。

**根因不在 liuqin 开发分支。** 分支相对 v7.4 没有改动 UFS 主机、UFS PHY 或
UIC/复位代码；唯一相关的 850 MHz 分支在当前设备上从未执行（实测时钟
75/300 MHz）。扩根、ext4 和故障时反复报错的扇区也都不是原因。问题落在主线
UFS/QMP PHY 的恢复路径：链路出错后 PHY 无法重新锁定；热重启没有重新给
UFS/PHY 上电，坏状态会延续，冷启动重新上电才能清除。

## 环境与复现条件

- UFS 设备：SAMSUNG KLUDG4UHGC-B0E1 rev 1202；主机 `ufs_version=0x300`。
- 根文件系统：`/dev/sda36`，ext4。
- 故障时链路 active、时钟 300 MHz、1 个在途请求；`saved_err=0x4`，
  `saved_uic_err=0x4`（DL TCx replay）。
- 故障前为排除空闲低功耗，曾临时设置 `auto_hibern8=0`、
  `clkgate_enable=0`、`rpm_lvl=0`、`spm_lvl=0`，所有 SCSI 设备
  `power/control=on`；`clkscale_enable=1`。**这是一次测试条件，致命恢复发生在
  这个状态下。** 该设置不能解释首个 DL 错误，但可能影响后续复位行为；重启后
  已恢复默认。

## 时间线

1. 启动后 16.7 s：`saved_err 0x4, saved_uic_err 0x4`，错误处理后回到
   `HBA state operational`。随后 73–367 s 出现多次 `saved_uic_err 0x2`
   （DL NAC），均被处理；`Auto-hibernate errors` 为 0。
2. 启动后约 3376 s，在打开应用、链路 300 MHz 且有 I/O 时，再次出现
   `saved_err 0x4, saved_uic_err 0x4`。error handler 记录 1 个在途请求、
   链路 active、时钟 300 MHz。
3. 复位时连续出现 `Failed to calibrate PHY: -110`、
   `Enabling the controller failed`。同一轮恢复共 6 次 Host Reset，最终
   `ufshcd_host_reset_and_restore: Host init failed -5`、
   `reset and restore failed with err -5`、`HBA state error`。
4. 此后从 3841 s 起，`sector 32677480` 的 READ 持续报 I/O error，直到桌面
   卡死。控制器已不可用，应用对同一文件的反复读取只是让同一错误重复出现；
   **这不是该扇区损坏的证据。**
5. `sudo reboot` 后继续出现 `ufshcd_check_errors` 并最终以 I/O error 卡死；
   完整断电再冷启动成功。

## 关键日志

```text
[ 3376.620139] ufshcd_check_errors: saved_err 0x4 saved_uic_err 0x4
[ 3377.954884] ufshcd_err_handler started; ... saved_err = 0x4; saved_uic_err = 0x4
[ 3377.956780] UFS Host state=0
[ 3377.958363] 1 outstanding reqs, tasks=0x0
[ 3377.976592] clk: core_clk, rate: 300000000
[ 3377.976592] clk: core_clk_unipro, rate: 300000000
[ 3378.028956] Failed to calibrate PHY: -110
[ 3378.029472] Enabling the controller failed
[ 3378.033125] ufshcd_host_reset_and_restore: Host init failed -5
[ 3378.046843] ufshcd_err_handler: reset and restore failed with err -5
[ 3378.047594] ufshcd_err_handler finished; HBA state error
```

故障时的 `stats`：`Data Link Layer errors 23`、`Auto-hibernate errors 0`、
`Logical Unit Resets 7`、`Host Resets 6`；`saved_err` 保持 `4`。最后一项说明
错误处理退出时没有清掉错误，进入了不可恢复状态。

## 原因判断

- **触发点**：活跃链路下的 DL TCx replay。它可能在负载、时钟/档位变化或
  链路余量不足时出现；现有数据不能区分这是 PHY/器件的物理余量，还是主线
  驱动时序。
- **致命点**：错误恢复执行 host reset 时，QMP PHY 一直无法重新锁定。
  `phy_calibrate()` 依赖一次真正的 PHY 下电再上电，并读取 `PCS_READY`
  超时（10 ms）。`ufs-qcom.c` 却用 Generic PHY 内部 `phy->power_count`
  判断是否调用一次 `phy_power_off()`；当重复的 `phy_power_on()` 让引用计数
  大于零时，这次 `phy_power_off()` 不会触发 QMP PHY 真正下电，校准就在已
  上电的 PHY 上执行并必然超时。重试时状态不变，6 次 Host Reset 全部失败，
  驱动最终放弃恢复并把 HBA 置为 `error`，导致所有上层 I/O 卡在错误状态。
  同一恢复路径还有 API 顺序问题：`phy_init()` 在首次 `phy_power_on()` 之后
  才调用。
- **为什么热重启无效**：`sudo reboot` 在这次没有重新给 UFS/PHY 上电，PHY 的
  失败状态在重启后仍在，因此故障复现；完整断电才会重新上电并校准。
- **分支排除**：`liuqin-7.4-test` 相对 v7.4 在 `drivers/ufs`、QMP UFS PHY
  驱动文件和 UFS 相关 DTS 节点上没有净改动；UFS 节点及供电定义与旧
  `liuqin-sm8475`/回退内核一致。分支历史中曾带入并随后删除 850 MHz 分支，
  最终树中同样没有这段代码；DTS 上限为 300 MHz，实机日志为 75/300 MHz，
  该分支未执行。UFS/QMP PHY 的复位和校准代码从 7.3 到 7.4 也没有实质变化，
  所以不能把它表述为
  “7.4 分支新增的回归”；是否是 7.4 相比旧内核让首个 DL 错误更易出现，
  还需要旧内核对照。
- **排除项**：`resize2fs`/`ext4lazyinit` 不是原因（启动后 16.7 s 就有链路
  错误，且冷启动恢复）；`sector 32677480` 不是坏扇区；空闲 Hibern8 也不是
  唯一触发（关闭低功耗后仍在活跃 I/O 中出错）。

## 修复

恢复路径的两个缺陷已提交到 `liuqin-7.4-test`（基于 v7.4 + 有序设备补丁）：

- `8e9ccb194afc` scsi: ufs: qcom: call phy_init() before phy_power_on()
- `e2cc4662d4a7` scsi: ufs: qcom: keep separate track of PHY power state

第一个提交把 `phy_init()` 移入 `ufs_qcom_init()`，在任何 `phy_power_on()`
之前调用，并去掉恢复失败时 `phy_exit()` 的错误回滚。第二个提交在
`ufs_qcom_host` 中维护 `phy_powered_on`，用幂等的上电/下电辅助函数统一
`ufs_qcom_setup_clocks()`、`ufs_qcom_power_up_sequence()` 和
`ufs_qcom_exit()` 里的 PHY 调用，使每次恢复的 `phy_calibrate()` 之前都确实
执行 QMP PHY 的下电和上电，不再依赖 Generic PHY 的 `phy->power_count`。

本修复只针对恢复路径，不解释也不修改首个 DL TCx replay 的触发；若链路错误
再次出现，应能自动恢复。上游对同一问题已有 2026 年 3 月的
[讨论与补丁系列](https://lore.kernel.org/linux-phy/20260327112858.r5lpqygtvsane2vf@skbuf/)，
本地修复是其中的小范围实现，等主线合并后再对齐或替换。

实机验证（`kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7`）：启动后 31.4 s 和
38.8 s 各自然出现一次 `saved_err 0x4 saved_uic_err 0x4`，且 `force_reset=0`。
两次都由 `ufshcd_err_handler` 进入一次恢复，约 0.3 s 后结束于
`HBA state operational`；日志没有 `phy initialization timed-out`、
`Failed to calibrate PHY`、`Enabling the controller failed`、
`Host init failed`、`HBA state error` 或 `phy_power_on was called before
phy_init`。随后 UFS debugfs `stats` 的 Host Resets 增加，`saved_err` 和
`saved_uic_err` 归零。因此事故中“链路错误后恢复失败并导致 HBA 进入 error”
的致命问题已确认修复。DL 错误本身仍会出现，见下节。

## DL TCx replay 触发原因调查

恢复路径已修复不等于首个链路错误已解决。当前数据表明 DL TCx replay 在启动后
数十秒即可自然出现，且此前关闭 auto-hibern8/clkgate 后仍会发生；下一步按以下
顺序缩小范围：

1. **记录事件现场**：保留完整 `dmesg`（不要只 grep `ufshcd_check_errors`），
   读取 `dl_err[...]` 的原始 UECDL 值、`pa_err` 计数、Host state、当前时钟/
   档位和在途请求数，并对比 UFS debugfs `stats` 中 PA/DL 计数的变化。确认
   错误是否伴随 PA/lane error、LINERESET、hibern8 进出、档位变化或设备
   reset。主线只在 Samsung 器件上启用
   `UFS_DEVICE_QUIRK_RECOVERY_FROM_DL_NAC_ERRORS`，该 quirk 把 NAC/TCx
   replay 映射为 `saved_uic_err`（0x2/0x4）并触发恢复，但不解决触发原因。
2. **相关性实验**（一次只改一个变量，带备份）：默认参数下记录错误发生前的
   操作（启动服务、首次大 I/O、打开应用、休眠/唤醒、温/热重启）；分别对比
   `clkscale_enable=0`、不同 PM 级别、空闲与负载。再用旧回退内核在同等负载下
   长时间对照，判断是否是 7.4 或 liuqin 设备增量带来的时序差异。
3. **物理链路与器件**：Qualcomm 对 PA/DL 非零计数的说明是 AP 与 UFS 器件间
   信号质量不足，需要硬件、软件和 UFS 器件厂商共同定位；其下游驱动还会打印
   `pa_lane_*_err_cnt`、`dl_tcx_replay_timer_expired_err_cnt` 等细分计数，
   主线当前主要提供汇总 `stats` 和事件历史中的寄存器值。需核对 Samsung
   器件 rev/firmware、板级供电与走线，并与 vendor/stock 内核的 PHY 配置和
   日志对照。
4. **主线相关讨论**：
   - 2015 年 Yaniv Gardi 的 [DL NAC 恢复补丁](https://lkml.iu.edu/hypermail/linux/kernel/1509.1/03362.html)
     引入了 Samsung 器件的 DL NAC 恢复和 `saved_uic_err` 处理方式。
   - 2023 年 Qualcomm 在 PISI/reboot 测试中报告 SM8350/SM8450/SM8550 的
     UECPA/UECDL，[提出在 device reset 前先做 host reset](https://lkml.iu.edu/2311.3/03266.html)；
     该方案因 `device_reset` 回调语义问题未合入主线，本分支也曾试验后回退。
   - 2026 年 Can Guo 的 TX EQTR 健壮性补丁改善了训练路径，但主线只在
     `host->hw_ver.major >= 0x7` 时启用 `UFSHCD_CAP_TX_EQUALIZATION`，
     SM8475 不满足该条件，相关修复不直接适用。
   - 现有主线讨论没有给出 SM8475 + 该 Samsung 器件 DL TCx replay 的确定
     触发原因；当前优先级是先积累触发相关性数据，再决定是否改 PHY 表或
     调整链路时序。
