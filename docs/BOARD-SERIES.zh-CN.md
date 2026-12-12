# liuqin 板级系列：同名变体、面板与上游拆分

状态：2026-12-12 调研，未发信。上游基线 v7.4-rc7
（`b3b75d4f18`），下游基线 kernel-ark 7.3.8。

## 0. 结论

liuqin 是 Xiaomi Pad 6 Pro（SM8475）。同一个商品名下至少有两种显示模块：

| 变体 | 面板模块 | DDIC | 本机 |
|---|---|---|---|
| 天马 | `m81_36_02_0a` | Novatek NT36532 | 是（`m81_36_02_0a`） |
| CSOT | `m81_42_02_0b` | Novatek NT36532 | 否 |

两种模块的时序、DSC、复位序列、供电和物理尺寸完全相同，差别只有：

- `qcom,mdss-dsi-on-command`：天马 2047 字节（216 包），CSOT 1842 字节；
- `mi,panel-id`：天马 `0x4d3831 0x50360200`，CSOT `0x4d3831 0x50420200`；
- 触摸固件：`..._m81_fw_tm.bin` 与 `..._m81_fw_csot.bin` 不能互换。

因此上游按“每个面板模块一个 DTS + 一个 panel compatible”组织，沿用
`sm8250-xiaomi-elish-{csot,boe}.dts` 和 `sdm845-xiaomi-beryllium-{tianma,ebbg}.dts`
的先例。**不要**用一个 compatible 加 `panel_module=` 参数、`saved_command_line`
判断或机器名分支来选面板；这三种写法上游都不会收。

建议的文件布局：

```
arch/arm64/boot/dts/qcom/
  sm8475-xiaomi-liuqin-common.dtsi
  sm8475-xiaomi-liuqin-tianma.dts
  sm8475-xiaomi-liuqin-csot.dts
```

板级 compatible 采用 beryllium 的“变体在前、通用在后”形式：

```dts
/* tianma */
compatible = "xiaomi,liuqin-tianma", "xiaomi,liuqin", "qcom,sm8475";
/* csot */
compatible = "xiaomi,liuqin-csot", "xiaomi,liuqin", "qcom,sm8475";
```

面板 compatible：

```dts
/* tianma */
compatible = "xiaomi,liuqin-tianma-nt36532", "novatek,nt36532";
/* csot */
compatible = "xiaomi,liuqin-csot-nt36532", "novatek,nt36532";
```

`qcom,sm8475` 目前不在上游 `Documentation/devicetree/bindings/arm/qcom.yaml`
里；它要和 `sm8475.dtsi` 一起在 SoC 前置系列里加，或者板级先回落
`qcom,sm8450`。这个决定不要拖到 DTS 补丁里临时改。

## 0.1 SM8475 在主线的状态（2026-12-12 核实）

**没有完整的 SM8475 平台**：

- 没有 `arch/arm64/boot/dts/qcom/sm8475.dtsi`，也没有任何 SM8475 板级 DTS；
- `Documentation/devicetree/bindings/arm/qcom.yaml` 没有 `qcom,sm8475`；
- 没有 `qcom,sm8475` 的 UBWC/PD mapper/cpufreq 显式条目。

**但 SoC 驱动已经够用，不需要先写新驱动**：

| 块 | 主线状态 |
|---|---|
| GCC / CAMCC / DISPCC / GPUCC / VIDEOCC | 有 `qcom,sm8475-*` compatible 和专用 PLL 配置 |
| PCIe0 PHY | 有 `qcom,sm8475-qmp-gen3x1-pcie-phy` |
| UFS PHY | 有 `qcom,sm8475-qmp-ufs-phy` |
| USB3-DP combo PHY | 有 `qcom,sm8475-qmp-usb3-dp-phy` |
| 音频 sndcard | 有 `qcom,sm8475-sndcard` |
| socinfo | 有 SM8475/SM8475P/SM8475_2 的 SoC ID |
| UBWC / PD mapper / cpufreq | 可用 `qcom,sm8450` fallback，数据与 SM8475 相同 |
| eUSB2 PHY / bwmon | 可用 `qcom,sm8550` / `qcom,sc7280` / `qcom,sdm845` fallback |

**不用等的在途系列**：

- `pinctrl: qcom: Add SM8475 pinctrl driver` v2（Esteban，2026-08-02）：
  Konrad 已明确说相对 SM8450 只有一个未使用的 pin 98 debug mux，系列不必要；
  liuqin 也没有用 pin 98。直接用 `qcom,sm8450-tlmm`，删掉下游的
  `&tlmm { compatible = "qcom,sm8475-tlmm"; }`。
- `pmic-glink` v4（2026-08-29）：只是 binding 加
  `qcom,sm8475-pmic-glink` → `qcom,sm8450-pmic-glink` fallback，且 changelog
  还有 `EDITME`；首版直接用 sm8450 fallback 即可。

**结论**：SoC 前置不是大工程，最小系列是
`qcom.yaml` + `sm8475.dtsi` + 一个 RPMH `LOW_SVS_L2` level；不需要新的
pinctrl/pmic-glink 驱动。真正的阻塞在板级外设：面板、触摸、背光、键盘等
驱动和真机验证。详细审计见 [`SM8475-PREREQ.zh-CN.md`](SM8475-PREREQ.zh-CN.md)。

## 1. 证据：原厂 V14.0.9.0 DTBO

从 `liuqin_images_V14.0.9.0.TMYCNXM_13.0/images/dtbo.img` 拆出的
`entry.3` 里，两个面板节点分别是：

- `fragment@282`：`qcom,mdss_dsi_m81_36_02_0a_dualdsi_dsc_lcd_video`
- `fragment@283`：`qcom,mdss_dsi_m81_42_02_0b_dualdsi_dsc_lcd_video`

逐项比对：

| 属性 | 天马 | CSOT | 结论 |
|---|---|---|---|
| `qcom,mdss-dsi-panel-clockrate` | `0x3c061800` | `0x3c061800` | 相同 |
| `width x height` | 1800 x 2880 | 1800 x 2880 | 相同 |
| `framerate` | 120 | 120 | 相同 |
| H porch (front/back/pulse) | 100 / 46 / 2 | 100 / 46 / 2 | 相同 |
| V porch (front/back/pulse) | 26 / 214 / 2 | 26 / 214 / 2 | 相同 |
| DSC | 450 x 20，2 slice/pkt，8 bpc，8 bpp | 同左 | 相同 |
| `qcom,mdss-dsi-reset-sequence` | `<0 10 1 3 0 3 1 15>` | 同左 | 相同 |
| `qcom,panel-supply-entries` | `<0x827>` | `<0x827>` | 同一组供电 |
| 物理尺寸 | 148.0 x 236.7 mm | 148.0 x 236.7 mm | 相同 |
| `mi,panel-id` | `0x4d3831 0x50360200` | `0x4d3831 0x50420200` | 不同 |
| on-command | 2047 字节 | 1842 字节 | 不同 |

也就是说，**只有 init 序列和模块 ID 不同**；mode、DSC、PHY timing、reset、
供电都可以共用。这正好适合“common dtsi + 每个模块一个变体 DTS”。

## 2. 当前下游 DTS / 驱动里必须拆掉的东西

| 位置 | 现状 | 上游形状 |
|---|---|---|
| `sm8475-xiaomi-liuqin.dts` 面板节点 | `compatible = "xiaomi,pipa-nt36532"`，借 pipa（Pad 6S Pro）的 desc | 用 liuqin 自己的两个 compatible；pipa 只作数据参考 |
| 面板驱动 | `panel_module=` 模块参数，`csot` 时切 desc | 每个 compatible 一份 `panel_info`，没有运行时参数 |
| 触摸驱动 | `saved_command_line` 里 `strstr("mdss_dsi_m81_36_02_0a")` 选固件 | 变体 DTS 的 `firmware-name` 直接指定；驱动只读 DT |
| DTS 面板供电 | 三路 `vddio` / `dvddbuck` / `dvddldo` | 按面板上游计划：第一版只保留 `vddio`，DVDD 由 common dtsi 的固定 regulator 常开；若要完整电源模型再扩 binding |
| 面板 reset | `GPIO_ACTIVE_HIGH` + 驱动自己的波形 | 按 DTS 极性 + 每面板 reset 回调；两个模块波形相同，可共用 |

不要再把 liuqin 的面板 compatible 写成 `xiaomi,pipa-nt36532`：`pipa` 是
Xiaomi Pad 6（SM8250），`sheng` 是 Pad 6S Pro（SM8550），都和 Pad 6 Pro
（`liuqin`，SM8475）不是同一台机器。pipa 的 11 吋面板数据可以借来对照，
但 compatible 必须写 liuqin。

## 3. 上游先例

| 先例 | 做法 | 对 liuqin 的意义 |
|---|---|---|
| `sm8250-xiaomi-elish-{csot,boe}.dts` | `sm8250-xiaomi-elish-common.dtsi` + 两个变体；板级 compatible 都是 `xiaomi,elish`；面板 compatible 区分 CSOT/BOE | 同一商品名、不同面板，直接可照搬 |
| `sdm845-xiaomi-beryllium-{tianma,ebbg}.dts` | common dtsi + 两个变体；板级 compatible 为 `xiaomi,beryllium-tianma` / `xiaomi,beryllium-ebbg`，再回落 `xiaomi,beryllium` | 变体在 compatible 里可见，适合 liuqin |
| `x1e78100-lenovo-thinkpad-t14s-{lcd,oled}.dts` | 同一机型按屏幕类型拆 DTS | 上游接受“一个硬件变体一个 DTS” |

结论：拆 DTS 不是“多此一举”，是上游已经接受的组织方式；反而单 DTS + 运行时
选面板会被问“为什么硬件差异不写在 DT 里”。

## 4. 线刷包版本差异怎么处理

本机装的是 V14.0.9.0.TMYCNXM（Android 13）：`dtbo.img` 38 个 entry，
`vendor_boot` 11 个 base DTB。手头的 OS2.0.6.0 包是 44 + 14。两件事要分开：

1. **下游装配**：`tools/build-liuqin-fedora-boot.sh` 用 `STOCK_ROM` 选 analysis
   set，必须和设备在装的 ROM 一致。ABL 的私有 DTB 检查认的是那套 overlay /
   symbol；混用不同 ROM 的 base DTB 与 dtbo 可能直接启动失败。这不是上游问题，
   但每次换 ROM 都要重跑装配并保留可回退 boot。
2. **上游 DTS**：不跟 ROM 版本走。ROM 只是硬件描述的证据来源；上游写的是
   “天马模块 / CSOT 模块”这两个硬件变体，不是“V14 的 DTS / OS2 的 DTS”。
   如果新 ROM 对**同一模块**改了 init 序列或 GPIO，那要先确认是不是新的面板
   revision；是的话加新 compatible / 新变体 DTS，不能悄悄改现有 compatible。

`mi,panel-id` 是厂商的模块标识，适合在收集数据时判断变体，不适合当上游 DT
属性；上游用 compatible 表达。

判断“是不是新变体”的标准不是 ROM 版本号，而是硬件是否真的不同：面板模块、
触摸固件、供电/GPIO 走线这些能区分硬件的，才拆 compatible/DTS；只是厂商
属性、亮度表、DFPS 列表随 ROM 改的，不拆，也不要写进 compatible。

## 5. 驱动与 binding 拆分

### 5.1 面板

`panel-novatek-nt36532.c` 现在只支持 OnePlus Pad 2 的 `csot,ppc100hb1-1`。
liuqin 需要：

- 两个 `panel_info`（天马 / CSOT），共享 `pipa_mode_120` 与 DSC 配置；
- 各自的 init 序列（天马 216 包、CSOT 1842 字节）；
- `of_match` 增加两个 liuqin compatible；
- 删除 `panel_module` 参数和任何 cmdline 分支。

binding `novatek,nt36532.yaml` 增加两个 compatible 及 `novatek,nt36532`
fallback；如果第一版只保留 `vddio-supply`，binding 不扩供电属性。

### 5.2 触摸

NT36523 驱动（下游新增）目前按 cmdline 选固件。上游形状是：

- 变体 DTS 写 `firmware-name = "novatek/liuqin/novatek_nt36532_m81_fw_tm.bin"`
  或 `..._csot.bin`；
- 驱动删掉 `saved_command_line` 判断和 `LIUQIN_TOUCH_FW_*` 常量；
- 如果驱动要上游，binding 增加 `firmware-name`（或复用已有的通用属性），
  并把两个固件送 linux-firmware；送不进去之前，触摸驱动留在下游。

## 6. 打包与装机

- 内核同时编两个 DTB：
  `sm8475-xiaomi-liuqin-tianma.dtb`、`sm8475-xiaomi-liuqin-csot.dtb`。
- boot.img 装配增加 `LIUQIN_PANEL=tianma|csot`（默认 `tianma`，本机就是天马）；
  `LIUQIN_PANEL=auto` 时从设备在装 ROM 的 `msm_drm.dsi_display0=` 或
  `mi,panel-id` 判断，判断不出就拒绝，不要猜。
- 一张 boot.img 同时覆盖两种面板：只有在面板驱动里读 DDIC ID、再选 init 序列
  时才成立。因为 mode/DSC/供电都一样，技术上可行，但这是新的驱动行为，需要
  单独和 DRM 维护者谈；不要放进第一批 DTS 系列。
- 换 ROM 后重新跑 analysis + 装配，保留旧 boot.img；面板/触摸异常先回退。

## 7. 上游提交顺序

1. SM8475 SoC 前置（`qcom.yaml` + `sm8475.dtsi` + RPMH level）——独立系列；
   不需要新的 pinctrl/pmic-glink 驱动。
2. `dt-bindings: display: panel: add the liuqin NT36532 compatibles`。
3. `drm/panel: nt36532: add the Xiaomi Pad 6 Pro panels`（两个 panel_info）。
4. `Input: novatek: ...`（如果触摸驱动同批上游；否则留到后面）。
5. `arm64: dts: qcom: add the Xiaomi Pad 6 Pro common board`。
6. `arm64: dts: qcom: add the Xiaomi Pad 6 Pro (Tianma)`。
7. `arm64: dts: qcom: add the Xiaomi Pad 6 Pro (CSOT)`。
8. `arm64: dts: qcom: Makefile` 两条 dtb。

每个补丁的 cover letter 要写证据等级：天马有本机实测；CSOT 只有原厂 DTBO，
没有整机，不能写“已验证”。DTS 系列依赖 SoC 系列，先发 SoC 或明确写依赖。

## 8. 验收矩阵

| 项 | 天马 | CSOT |
|---|---|---|
| 冷启动出图 | 已实测（下游 7.3.8） | 待整机 |
| 息屏/亮屏 | 已实测 | 待整机 |
| 亮度/背光 | 已实测 | 待整机 |
| 触摸两半 | 已实测（`_tm` 固件） | 待整机（`_csot` 固件） |
| 触摸笔 | 已实测 | 待整机 |
| suspend/resume | 已实测 | 待整机 |
| 双 DSI bonded / DSC | 已实测 | 时序相同，仍待整机 |

## 9. 待定

- 面板供电模型：第一版只 `vddio`，还是扩 binding 支持三路；后者更准确，
  但会把 binding 和驱动改动扩大。
- reset 波形：两个模块相同，是否值得为 liuqin 加 `reset_sequence` 回调，
  还是复用默认波形。
- CSOT 的 init 序列来源只有原厂 DTBO（和 pmOS pipa 数据），没有本机验证；
  发之前要决定是“同系列但标注未实测”，还是等有 CSOT 整机再发。
- 触摸驱动是否同批上游；固件能否进 linux-firmware。
