# 全量 7.4 port 的影响审计（2026-12-12）

分支：`linux/liuqin-7.4-test`
第一个 commit：`bda4886d5a7b`（86 个设备文件）
修复 commit：`71721ea427be`（把设备改动合并回 7.4，而不是覆盖 7.4）
fallback 修复：`563dc21f4bd2`

## 1. 方法

对每个在 7.3.8 基座里存在的文件做三方合并：

- ours = `linux` 7.4 上游文件；
- base = kernel-ark `origin/fedora-7.3`；
- theirs = kernel-ark `liuqin-fedora`。

这样保留 7.4 的上游改动，只叠加 liuqin delta；不是把 7.3.8 文件整体覆盖。

## 2. 结果

- 65 个文件 clean merge；
- 5 个冲突，逐个处理；
- 新增文件（nt36523、qseecom、hid-nanosic、eUSB2 repeater、earlycon-simplefb 等）直接保留；
- Kconfig/Makefile 合并后 **没有删除 7.4 的条目**（`tty/serial`、`phy/qualcomm`、`input/touchscreen`、`hid`、`misc`、`tee` 都检查过）。

### 五个冲突的处理

| 文件 | 处理 |
|---|---|
| `drivers/misc/Kconfig` | 保留 7.4 的 TC9564 和设备的 FPC1020 两项 |
| `drivers/power/reset/qcom-pon.c` | 加上设备的 `baseaddr`/`pbs_baseaddr` 字段，保留 7.4 结构 |
| `drivers/remoteproc/qcom_q6v5_pas.c` | 保留 7.4 的 `tmd_name`，再加设备的 `slpi_auto_boot` 参数 |
| `drivers/usb/typec/ucsi/ucsi.c` | **保留 7.4 的 retry 逻辑**，丢掉旧设备 hunk；UCSI 走 Vladyslav v3 |
| `sound/soc/codecs/cs35l41.c` | 同时保留 7.4 的 `auto_selectable_formats` 和设备的 `set_tdm_slot` |

### 额外修正

- `drivers/video/backlight/ktz8866.c` 直接回到 7.4 上游：liuqin 只有一颗
  KTZ8866，不需要 fork 的双芯片全局指针。
- `drivers/ufs/host/ufs-qcom.c` 合并后只保留 850 MHz case，没有覆盖 7.4 的
  UFS 改动。
- `drivers/i2c`、`a6xx_gmu`、`q6apm-dai` 等合并后都是“少量设备增量”，
  不再出现数百行 7.4 代码被删。

## 3. 仍然存在的测试树例外

这两个文件仍是设备 fork 版本，**不能原样进上游**：

1. `sound/soc/qcom/sc8280xp.c`
   - 仍删掉约 123 行 7.4 的 machine-driver 代码（nord/cs35l41 等）；
   - 测试树只跑 liuqin，影响面可控；
   - 拆上游时必须从 7.4 文件出发，只取 E8/E9 的 liuqin TDM 逻辑。
2. `drivers/gpu/drm/panel/panel-novatek-nt36532.c`
   - 设备版本带有 liuqin 天马/CSOT 数据，但删掉了 7.4 的部分 CSOT 代码；
   - 拆上游时以主线 NT36532 驱动为 base，加 liuqin panel data，不能整文件复制。

## 4. 对其它板卡/子系统的影响

- DTS 只增加 `sm8475.dtsi` 和 liuqin board，没有改公共 `sm8450.dtsi`；
- Kconfig/Makefile 合并后没有删除 7.4 条目；
- `ucsi.c` 选择 7.4 实现，没有带回旧设备的 PPM_RESET 行为；
- `ktz8866` 用上游单芯片驱动，没有引入双芯片全局指针；
- `of/platform.c`、`qcom_scm.c`、`pmic_glink.c` 等合并后只留设备增量，
  但尚未编译验证。

## 5. 未验证/风险

- 没有内核编译、`dtbs_check`、上机；
- 7.3.8 驱动在 7.4 API 下可能编译失败；
- 全量 board DTS 仍包含触摸/键盘/相机/传感器节点，部分驱动可能 probe 失败；
- `sc8280xp.c` 和 panel 是测试树例外，上游拆 series 时必须重做；
- UCSI 选择上游意味着测试树可能缺少 7.3 的 role/restart 行为，等
  Vladyslav v3 或后续 backport。

## 6. 结论

第一个全量 commit 确实把一些 7.3.8 文件整体覆盖到了 7.4；修复 commit 已把
能合并的 65 个文件改回“7.4 + 设备增量”。现在只剩两个**明确标注的测试树
例外**，不会再出现“为了 liuqin 把 7.4 公共代码大面积回退”的情况。

## 7. 本轮实际发现并修复的问题

### 7.1 liuqin root compatible 缺少 SM8450 fallback

全量 board 原本写：

```dts
compatible = "xiaomi,liuqin", "qcom,sm8475";
```

但 `qcom.yaml` 和我们的上游 series 设计是：

```dts
compatible = "xiaomi,liuqin", "qcom,sm8475", "qcom,sm8450";
```

缺 fallback 时，UBWC、PD mapper、cpufreq-dt blocklist 这些只匹配
`qcom,sm8450` 的驱动不会生效。已在测试树修复（`563dc21f4bd2`），
这也是实际会影响启动/显示/性能的适配问题，不只是补丁格式问题。

### 7.2 pinctrl 不需要新驱动

Esteban v2 的 1462 行 pinctrl-sm8475 被 Konrad 认为不必要；liuqin 也没有
用 pin 98。测试树没有强制引入 pinctrl-sm8475，board 使用 sm8450 TLMM。
`CONFIG_PINCTRL_SM8475` 在配置里是残留，olddefconfig 会丢掉，不影响启动。

### 7.3 pmic-glink 先走 fallback

board 里 `qcom,sm8475-pmic-glink` 还没有 upstream binding，但后面有
`qcom,sm8450-pmic-glink` 和 `qcom,pmic-glink`，驱动可以匹配 fallback。
测试阶段不依赖 Esteban v4。

### 7.4 不要盲目把 sndcard 改成 sm8475

主线 `qcom,sm8475-sndcard` 的 `sm8475_priv_data` 没有 liuqin 的 TDM 数据；
board 使用 `qcom,sm8450-sndcard` 是因为 `sm8450_priv_data` 里带有 Xiaomi
平板的 TDM 配置。这个不要按 SoC 名字“顺手修正”。

### 7.5 仍待 CI 验证

- 面板驱动是设备版本，未编译；
- `sc8280xp.c` 是测试树例外；
- UCSI 选择 7.4 实现，测试树可能缺少旧的 role/restart 行为；
- 全量 board 里触摸/键盘/相机/传感器节点可能 probe 失败，但不影响先看屏幕。
