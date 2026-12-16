# SM8475 SoC 前置审计（2026-12-12）

范围：liuqin 的 SoC 基座，不包含板级外设（面板、触摸、背光、键盘、传感器）
和相机。结论只针对当前 `linux/master`（`b3b75d4f18`）和 kernel-ark
`liuqin-fedora` 的 `sm8475.dtsi`。

## 0. 结论

**SM8475 的完整平台还没有进主线，但没有必要先写 pinctrl/pmic-glink 驱动。**

- 主线没有 `sm8475.dtsi`、没有 `qcom,sm8475` 的 `qcom.yaml` 条目；
- 但 clock/PHY/音频等一批驱动已有 SM8475 compatible；
- pinctrl 的“差异”只是一个未使用的 debug mux（Konrad 已明确说 Esteban 的
  新驱动系列不必要）；
- pmic-glink 可以用 SM8450 fallback，v4 binding 不是硬依赖；
- eUSB2 PHY、bwmon 可以先用已有 fallback；
- UFS 850 在当前下游 DTS 里是注释掉的，不是首版阻塞项。

所以最小 SoC 系列可以只有 **qcom.yaml + `sm8475.dtsi` + 一个 RPMH level**，
不需要新的 SoC 驱动。真正的阻塞在板级外设和真机验证。

## 1. 主线现状

### 已有驱动支持

| 块 | 主线情况 |
|---|---|
| GCC / CAMCC / DISPCC / GPUCC / VIDEOCC | 有 `qcom,sm8475-*` compatible 和专用 PLL 数据 |
| PCIe0 Gen3x1 PHY | `qcom,sm8475-qmp-gen3x1-pcie-phy` |
| UFS PHY | `qcom,sm8475-qmp-ufs-phy` |
| USB3-DP combo PHY | `qcom,sm8475-qmp-usb3-dp-phy` |
| 音频 sndcard | `qcom,sm8475-sndcard` |
| socinfo | SM8475/SM8475P/SM8475_2 ID |
| interconnect / cpufreq / rpmhpd / llcc / SMMU | 用 SM8450 的驱动和 compatible |

### 缺失

- `arch/arm64/boot/dts/qcom/sm8475.dtsi`
- `Documentation/devicetree/bindings/arm/qcom.yaml` 的 `qcom,sm8475`
- `qcom,sm8475-snps-eusb2-phy`（可用 `qcom,sm8550-snps-eusb2-phy` fallback）
- `qcom,sm8475-llcc-bwmon` / `qcom,sm8475-cpu-bwmon`（可用 sc7280/sdm845 fallback）
- UFS 850 MHz 的 DTS OPP 和 `ufs-qcom` case（当前下游注释掉，未启用）
- `RPMH_REGULATOR_LEVEL_LOW_SVS_L2` 的 OPP 节点（liuqin GPU OPP 需要）

## 2. 在途系列：哪些要等，哪些不用等

### pinctrl：不用等，也不要发 Esteban v2

- Esteban 的 v2（2026-08-02）新增了 1462 行的 `pinctrl-sm8475.c`，并把
  `pinctrl-sm8450.h` 拆出来；
- Konrad 在 v2 评审里明确说：相对 SM8450 只有一个变化（pin 98 的
  `pll_clk_aux` debug mux），而且这个 mux 实际不用，**这个系列不必要**；
- Danila 2024 年的两行方案也只是给 pin 98 加 `pll_clk`，同样没有合并；
- liuqin 的板级 pinctrl 没有引用 pin 98。

**决定：liuqin DTS 直接用 `qcom,sm8450-tlmm`，删掉下游
`&tlmm { compatible = "qcom,sm8475-tlmm"; }`。不发 pinctrl 驱动。**

### pmic-glink：不阻塞

- Esteban 的 v4 只是 binding 增加
  `qcom,sm8475-pmic-glink` → `qcom,sm8450-pmic-glink` → `qcom,pmic-glink`
  的 fallback，而且 v4 的 changelog 还留着 `EDITME`，没有合并；
- liuqin 的 board DTS 已经同时列了 sm8475 和 sm8450 compatible；
- 首版直接用 `qcom,sm8450-pmic-glink` fallback 即可。

**决定：不等 v4；board DTS 不依赖 `qcom,sm8475-pmic-glink`。**

### eUSB2 PHY / bwmon：用 fallback

- `qcom,sm8475-snps-eusb2-phy` 主线没有，但
  `qcom,sm8550-snps-eusb2-phy` 的驱动/binding 已在，SM8475 下游也把它当
  fallback；
- `qcom,sm8475-llcc-bwmon`/`qcom,sm8475-cpu-bwmon` 没有，但
  `qcom,sc7280-llcc-bwmon`/`qcom,sdm845-bwmon` 的驱动/binding 已在；
- bwmon 不是首版启动必需，可以先不放，或只用 fallback。

**决定：首版 `sm8475.dtsi` 用 sm8550 eUSB2 fallback；bwmon 暂缓。**

### UFS 850：不是首版阻塞

- 下游 `sm8475.dtsi` 的 850 MHz `freq-table-hz` 是**注释掉**的；
- 主线 `ufs-qcom` 也没有 850 MHz case；
- 所以当前设备并不是跑 850；以后要启用，需要 DTS + driver + 实测。

**决定：UFS 850 留到后续系列，不阻塞首版 SoC DTS。**

### UBWC / PD mapper / cpufreq

下游各有一条 2–4 行补丁：

- `soc: qcom: ubwc: recognise the cape machine`
- `soc: qcom: pd_mapper: add SM8475 and cape domains`
- `cpufreq: blocklist SM8475 on cpufreq-dt`

如果 board compatible 写：

```dts
compatible = "xiaomi,liuqin", "qcom,sm8475", "qcom,sm8450";
```

这些驱动会匹配 `qcom,sm8450` fallback，使用与 SM8475 相同的数据
（UBWC hbb16、sm8350 PD domains、cpufreq-dt blocklist）。首版可以不发这
三条驱动补丁；以后要显式支持 SM8475 时再补。

## 3. 下游 `sm8475.dtsi` 的处理

下游文件只有 432 行，结构是 `#include "sm8450.dtsi"` + override。逐项处理：

| 下游内容 | 主线对应 | 首版动作 |
|---|---|---|
| `&camcc/&dispcc/&gcc/&gpucc/&videocc` compatible | 驱动已支持 | 保留 |
| `&tlmm` compatible = sm8475 | 不需要 | **删除** |
| `usb_1_hsphy` delete + eUSB2 节点 | 主线是 SM8450 7nm HS PHY | 保留 delete/readd，compatible 只用 `qcom,sm8550-snps-eusb2-phy` |
| `ufs_mem_phy` delete + 0x1d80000 节点 | 主线在 0x1d87000 | 保留 delete/readd，`qcom,sm8475-qmp-ufs-phy` |
| `pcie0`/`pcie0_phy`/`pcieport0` delete + 重加 | 主线已有 sm8450 节点 | 先尝试 **override compatible**（sm8550 controller、sm8475 PHY），不整节点重加；board gpio 再单独处理 |
| `pmu@19091000` / `pmu@190b6400` bwmon | 主线无 | **首版省略**，后续用 fallback 补 |
| CPU capacity/dyn-power | 主线无 | 放 `sm8475.dtsi`，属于 SoC 数据 |
| `&gpu` 注释块 | 无 | 删除 |
| `&ufs_mem_hc` 注释 freq-table | 无 | 删除 |
| `rpmhpd_opp_low_svs_l2` | 主线缺 | 在 `sm8475.dtsi` 里加 OPP level |
| `qcom,sm8475` root compatible | qcom.yaml 缺 | 新增 binding 条目，fallback sm8450 |

这样 `sm8475.dtsi` 会比下游的 432 行更小，不需要新驱动。

## 4. 建议的最小系列

### P1：SoC DTS

1. `dt-bindings: arm: qcom: document SM8475`
   - qcom.yaml 增加 `qcom,sm8475` → `qcom,sm8450` fallback；
2. `arm64: dts: qcom: add SM8475 SoC support`
   - 新增 `sm8475.dtsi`：clock/PHY compatible、UFS PHY、eUSB2 HS PHY、
     PCIe override、CPU capacity、RPMH LOW_SVS_L2；
   - 不包含 tlmm/pmic-glink/bwmon/UFS850；
3. 如需，`arm64: dts: qcom: sm8450: add RPMH LOW_SVS_L2`（或放在
   `sm8475.dtsi` 的 `&rpmhpd_opp_table` 里）。

首版不新增驱动。

### P2：板级

- panel/touch/backlight/keyboard 驱动先有 upstream 形状；
- `sm8475-xiaomi-liuqin-common.dtsi` + 天马/CSOT 变体；
- 串口/UFS/USB/PCIe 先点亮，再开显示/音频/传感器。

### P3：后续

- eUSB2/bwmon 的 SM8475 专用 compatible；
- UFS 850；
- pmic-glink v4；
- iris/video、UART20 CTS/RTS、mdss clock-names 等板级/视频项。

## 5. 验证

- CI：`arm64 defconfig` + `make dtbs`（只编 DTS，不跑本机内核）；
- liuqin：启动、UFS root、USB、PCIe WLAN、串口、suspend；
- 显示/触摸/音频在 P2 后验证；天马可本机，CSOT 需另一台；
- 每次改动保留可回退 boot。

## 6. 风险与待定

- `sm8475.dtsi` 的 provenance：下游文件头是 Danila Tikhonov 2024，
  BSD-3-Clause；提交前要保留版权并确认可以沿用/需要重写。
- 用 `qcom,sm8450` fallback 匹配 UBWC/PD/cpufreq 是语义上的兼容声明；
  如果 maintainer 不接受，再补三条小驱动补丁。
- PCIe 的 gpio/polarity、mdss clock-names、UART20 CTS/RTS 需要真机确认，
  不要整段照搬下游 `sm8450.dtsi` delta。
- `qcom,sm8475` 的 qcom.yaml 条目要等有 board DTS 一起发，避免无 user。
