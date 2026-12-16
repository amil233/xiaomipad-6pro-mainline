# liuqin 7.4 测试树：尚未加入的驱动/支持

范围：`linux/liuqin-7.4-test`，对照 kernel-ark 7.3.8 的 liuqin delta；
**相机和指纹不在本文范围**（相机 F、指纹 C3 已明确排除）。

## 1. 结论

“没有加进来”分三类：

1. **故意不搬**：上游已有等价实现，搬了反而回退；
2. **用 fallback**：SM8475 专用数据没加，靠 `qcom,sm8450` 匹配；
3. **真正缺失/未启用**：目前只有 iris/video、DP over USB-C、UART20 CTS/RTS
   等少数功能，另有可选的 bwmon。

## 2. 逐项

| 项 | 状态 | 原因 | 影响 | 后续 |
|---|---|---|---|---|
| `pinctrl-sm8475.c` | 未加 | Konrad 已说相对 SM8450 只差未使用的 pin98 debug mux；liuqin 不用 pin98 | 无 | 不写；用 sm8450 TLMM |
| `qcom_pd_mapper` SM8475/cape | 未加专用 entry | root compatible 有 `qcom,sm8450` fallback | ADSP/CDSP/SLPI 用 sm8350 domain 表，和 SM8475 相同；启动可用 | 若 maintainer 要求显式条目，再补 2 行 |
| `ubwc_config` SM8475/cape | 未加专用 entry | fallback 到 sm8450 hbb16 | 显示/GPU 的 UBWC 参数与 SM8475 相同 | 同上 |
| `cpufreq-dt-platdev` blocklist | 未加专用 entry | fallback 到 sm8450 blocklist | OSM cpufreq 仍走 qcom-cpufreq-hw | 同上 |
| `hci_qca` IBS reset | 未加设备 delta | 7.4 主线已有 HCI IBS 支持 | 蓝牙待机/复位行为可能和设备 fork 略有差异 | 实测 BT；需要时再对 7.4 做最小改动 |
| `phy-qcom-qmp-combo` DP delta | 未加设备 delta | 7.4 主线已有 SM8475 QMP combo 支持 | USB3/DP PHY 可用；DP 控制器仍 disabled | 开 DP 时再评估 |
| `drm/msm/dp/*` | 未加 | board 的 `&mdss_dp0` 明确 disabled；DP altmode 依赖链未解决 | **没有 USB-C DisplayPort 输出** | 后续单独做 DP/altmode |
| `fsa4480.c` | 未加 trace-only delta | 7.4 功能驱动已在；设备 delta 主要是 dev_dbg | 不影响 SBU/AUX 切换 | 不单独发 |
| `dsi_phy_7nm.c` bonded PLL mux | **已改**：每次 bias 使能都写 `PLL_SYSTEM_MUXES=0xc0` | disable 侧保留 7.4 PLL refcount；去掉 pre-seed 和早期写 | 解决 liuqin 的 bonded 面板黑屏；Qianhui v3 的位置在 SM8475 上无效 | 可作为 v3 的替代发上游，需非 bonded 平台验证 |
| `wcd-common.c` E13 | 未加（已回退到 7.4） | 导入的是已撤回的 v1 early-return | 7.4 原行为；liuqin 无 RX/MBHC，不影响当前使用 | 需要时用 codec regmap + 复查循环重做 |
| `iris` video / SM8450 platform data | 未加 | 主线 iris 驱动缺 SM8450 platform data；board `&iris` 已移除 | **没有视频硬解**；不影响启动/显示 | 单独 video series，先补 platform data |
| `a6xx_gmu.xml` | 未加 | 只是 GPU 寄存器/调试描述 | 不影响编译/基本 GPU | 需要 GPU 调试时再补 |
| `bwmon` SM8475 nodes | 未加 | 可选；fallback 驱动存在 | 没有带宽监控/DVFS 细调 | 需要时再加 |
| `UART20` CTS/RTS pinmux | 未加 | `sm8450.dtsi` 设备 delta 未整体搬 | 蓝牙 UART 可能缺流控 | 在 board DTS 补 pinmux |
| `qcom,sm8475-pmic-glink` binding | 未加专用 binding | board 有 sm8450 fallback | 驱动能 probe | Esteban v4 合并后再加 |
| 面板 binding (`xiaomi,pipa-nt36532` 等) | 未加正式 binding | 测试树用设备 panel 驱动；主线 binding 只列 csot | 测试可跑，dtbs_check 会报 | 拆 B13 时一起加 |
| `nanosic`/`fpc`/`camss`/`s5kjn1` 等 binding | 部分未加 | 驱动已加/相机排除；binding 未随测试树补 | 不影响测试启动；上游提交需要 | 拆 C/F 时补 |

## 3. 真正缺失的功能

按对 liuqin 日常使用的影响排序：

1. **video/iris**：没有视频硬解；需要 SM8450 iris platform data + DTS 节点。
2. **USB-C DisplayPort**：DP 控制器 disabled；需要 altmode/aux 链。
3. **UART20 流控**：蓝牙可能受影响；是 DTS pinmux，不是驱动。
4. **bwmon**：可选，影响带宽/DVFS 细调。
5. **相机、指纹**：明确排除，不在本文范围。

## 4. 不需要补的

- pinctrl-sm8475：不必要；
- pd_mapper/ubwc/cpufreq 专用条目：fallback 已覆盖，除非 maintainer 要求；
- qmp-combo/hci_qca/fsa4480：7.4 已有功能实现，设备 delta 不是必需；
- ktz8866 双芯片：liuqin 只有一颗，用上游单芯片驱动。

## 5. 结论

除了相机和指纹，当前测试树**没有缺一个会阻塞启动/显示的核心驱动**。
真正未启用的是 video/iris、DP over USB-C、UART20 流控和可选 bwmon；
其余是“用 fallback 或上游实现”而不是“驱动没写”。
