# 驱动上游化计划（面板 / 传感器 / 音频）

状态：2026-12-07 起草，未执行。上游基线是 `torvalds/linux` v7.4-rc6（工作区
`linux/`，`292ac9b693`）。本文件只列路线、提交拆分、验证方法和需要用户决定的事；
真正发信、开 MR、push 都由用户执行。

> 本文件是**面板 / 传感器 / 音频驱动**的详细计划。kernel-ark 上全部 liuqin
> 改动的清单、上游状态和批次排序见
> [`UPSTREAM-KERNEL.zh-CN.md`](UPSTREAM-KERNEL.zh-CN.md)；UCM、`iio-sensor-proxy`、
> `hexagonrpc`、topology、`linux-firmware` 和 Fedora 打包见
> [`UPSTREAM-USERSPACE.zh-CN.md`](UPSTREAM-USERSPACE.zh-CN.md)。

## 0. 一页结论

- **面板**：主线确有 NT36532 驱动（`47b823940e38`，v7.4-rc1，Junjie Cao），但只支持
  OnePlus Pad 2 的 `csot,ppc100hb1-1`。缺的不只是一个设备标识：驱动只认一路
  `vddio`、只有一套复位波形、PPS 和压缩写在 csot 的 init 里，而我们的天马
  `m81_36_02_0a` 需要三处结构改动加一块 panel_desc。另外 liuqin 板级 DTS 不在主线
  （`sm8475.dtsi` 都没有），所以先做“驱动 + binding”，DTS 留给后面的板级工程。
- **传感器**：内核里没有传感器驱动可上游（SSC 跑在 ADSP 里，走 FastRPC），可上游的是
  2 个 hexagonrpc 补丁 + 8 个 iio-sensor-proxy 补丁。其中冷插、可用性广播、退出清理
  这几项已有在审 MR（`!414` `!415` `!410`），hexagonrpc 的 `sns_reg_version` 也被
  PR #31 部分覆盖。先参与在途工作、只发剩下的独有补丁。
- **音频**：7.4 已有 sc8280xp 的 per-DAI 板级配置、SM8475 sndcard、AudioReach 的
  Audio-IF TDM 后端，我们的 E1–E5 已经在主线。现在适合发的是三个通用修复（LPASS
  宏时钟顺序、WCD938x RX 中断、CS35L41 `set_tdm_slot`）。板级的 TDM 策略、老 TDM
  sink、CS35L41 校准都依赖 liuqin DTS，而且校准那段“按卡名判断”的写法必须重做。
  topology、UCM、固件是另外三个仓库，等 card name 稳定后再动。
- **顺序**：面板（最接近可提交）→ 传感器（在途合作，最快变成“发行版直接用”）→
  音频通用修复 → 等板级工程立项后再做音频板级批。

## 1. 约束与工作方式

硬约束来自工作区 AGENTS.md：不在本机编译、不 push、上游只有 torvalds/linux。
上游化和日常改内核的验证方式不同，所以统一按下面的方式做：

1. **下游验证、上游形状**。设备只跑 kernel-ark 7.3.8；上游补丁按 v7.4-rc6 写。先在
   kernel-ark 上把同一功能改成“上游形状”（例如面板用
   `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT` 而不是 7.3.8 才有的 `dsc_slice_per_pkt`），
   CI 构建、上机验证；通过后再在 `linux/` 的 topic 分支上按 7.4 的代码重放。
   7.3.8 的补丁不能直接 cherry-pick 到 7.4：DSC 机制、AudioReach TDM、板级数据 API
   都换了形状。
2. **提交物**：`linux/` 里的本地 topic 分支 + `git format-patch` 产物 + cover letter
   + `scripts/get_maintainer.pl` 给出的收件人 + 发送命令。用户负责发信/开 MR。
3. **编译验证**：本机只跑 `scripts/checkpatch.pl --strict`、`get_maintainer.pl` 这类
   脚本。内核补丁的编译有两种选择（见第 8 节决定 6）：靠上游 0-day 机器人，或在
   GitHub 上给 fork 加一个一次性 `arm64 defconfig + W=1` 的 workflow。
4. **证据等级写进 cover letter**：真机实测（kernel-ark 7.3.8 上的等价实现）、只编译、
   只 review。不把“驱动 probe 成功”写成“显示正常”。

## 2. 面板

### 2.1 现状核对（2026-12-07，v7.4-rc6）

| 项 | 上游现状 | 本机需要 |
|---|---|---|
| 驱动 | `drivers/gpu/drm/panel/panel-novatek-nt36532.c`，`47b823940e38` 合入 v7.4-rc1 | 同一驱动加天马 desc |
| compatible | 只有 `csot,ppc100hb1-1` | 新增 liuqin 天马 |
| 电源 | `vddio-supply` 一路 | 面板由 3 路供电（`vddio`、`dvddbuck`、`dvddldo`） |
| 复位 | 固定的 `nt36532_reset()`（10/5/15 ms） | 天马波形 10/3/3/15 ms，且极性不同 |
| PPS/压缩 | 写在 `csot_init_sequence()` 内 `0x90`/PPS/`0x9d` | 本机在 `prepare()` 里补发 |
| DSC 分片 | `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`（v7.3 的 `ffa88de8dd`，msm 侧 `ce73a5db44`） | 天马 DSC 1.1，450×20，2 slice，正好等价 |
| in-tree user | 无（OnePlus Pad 2 的 DTS 也还没进） | liuqin DTS 不在主线，`sm8475.dtsi` 也没有 |

命名先例是同一家平板的 nt36523：`xiaomi,elish-boe-nt36523` /
`xiaomi,elish-csot-nt36523`，每个面板一个 compatible，每个变体一个 DTS
（`sm8250-xiaomi-elish-{boe,csot}.dts`）。liuqin 按同样形状做。

**2026-12-12 复查**：原厂 V14.0.9.0 DTBO 里天马 `m81_36_02_0a` 和 CSOT
`m81_42_02_0b` 的 clock、porch、DSC、reset、供电和物理尺寸完全相同，只有
`qcom,mdss-dsi-on-command`（216 包 vs 1842 字节）和 `mi,panel-id` 不同；
触摸固件也按模块分（`..._fw_tm.bin` / `..._fw_csot.bin`）。所以板级一定是
common dtsi + 两个变体 DTS，触摸变体靠 `firmware-name`，不能靠 cmdline。
文件布局、compatible 和提交顺序见
[`BOARD-SERIES.zh-CN.md`](BOARD-SERIES.zh-CN.md)。

### 2.2 决策（建议）

- **识别方式**：每个面板一个 compatible，建议
  `xiaomi,liuqin-tianma-nt36532` + fallback `novatek,nt36532`；将来板级 DTS 拆
  `liuqin-common.dtsi` + `-tianma.dts` / `-csot.dts`。主线里没有按 cmdline 选面板的
  先例（`saved_command_line` 在 `drivers/gpu/drm/` 里没有用户），ABL 的
  `mdss_dsi_m81_36_02_0a` 只能继续当下游兜底。
- **本次只提交天马**。CSOT `m81_42_02_0b` 的 desc 是从 pmOS 的 pipa 驱动搬的，本机
  没有那块面板，不能带“实测”字样；等有整机再说。
- **电源模型**：第一版只保留 `vddio-supply`，两路 1.3 V DVDD 继续由板级
  `regulator-fixed` 常开（现状），这样 binding 不用扩，也符合“bootloader splash
  还在扫出时不能断电”的现状。若 review 要求完整电源模型，再补成每面板的
  `supplies[]`。
- **删掉下游形状**：`panel_module=` 参数、`enable`/`disable`、`dsc_slice_per_pkt`、
  `prepare()` 里的 PPS。天马的 PPS/`0x9d`/压缩写进它自己的 init（与 csot 同形），
  复位按 DTS `GPIO_ACTIVE_LOW` + 逻辑 1/0/1/0 重写。

### 2.3 提交拆分

| # | 补丁 | 内容 |
|---|---|---|
| P1 | `dt-bindings: display: panel: document the liuqin Tianma NT36532 panel` | compatible 枚举 + 说明 |
| P2 | `drm/panel: nt36532: add the Xiaomi Pad 6 Pro Tianma panel` | panel_desc、init、reset hook、of_match |

`prepare()` 只在 `info->reset_sequence` 存在时走新路径，OnePlus 面板行为不变；
PPS/压缩都留在各自的 init 里，不改共享路径。这样 review 面最小。

### 2.4 步骤与判据

1. kernel-ark：把 B13 改成上游形状（去掉 `dsc_slice_per_pkt`、PPS 入 init、
   ACTIVE_LOW、单 `vddio`），CI 构建，上机确认**显示、触控、息屏/亮屏、冷启动**。
2. `linux/`：从 v7.4-rc6 建 `liuqin-panel`，重放 P1/P2，`checkpatch --strict`，
   生成 patch 和 cover letter。cover letter 要写清楚：为什么没有 DTS（板级未上游）、
   与 OnePlus 面板的差异（DSC 1.1/450 slice vs 1.2/750）、复位波形和 216 条 init 的
   来源（本机 DTBO + 实测）。
3. 用户发 `dri-devel`、`devicetree`，CC Neil Armstrong、Junjie Cao、Dmitry
   Baryshkov、Konrad Dybcio、`linux-arm-msm`。

完成标准：补丁被 `drm-misc-next` 接收；在那之前，设备上的 B13 保持可回退。

风险：maintainer 要求先有 DTS user；compatible 名或电源模型被要求改；init 序列
无法自证，只能靠实测说明。

## 3. 传感器

### 3.1 现状核对

- 内核侧没有“传感器驱动”可上游：传感器在 ADSP 的 SSC 里，AP 侧只经 FastRPC。
  可上游的是用户态三段栈：libssc（本机无补丁）、hexagonrpc（2 个补丁）、
  iio-sensor-proxy（8 个补丁，`device/sensors/patches/`）。
- 上游 iio-sensor-proxy master 在 `ca0d5b08`（3.9 + 一个 CI 提交）；本机 pin 在
  `0085ddf8`（3.9），补丁 baseline 基本对齐。
- 在途工作（2026-12-07 查 GitLab/GitHub）：

| 在途 | 内容 | 与本地补丁的关系 |
|---|---|---|
| iio-sensor-proxy `!414` | 向所有 client 广播 `Has*` 可用性 | ≈ 本地 0006 |
| iio-sensor-proxy `!415` | 把 discovery 挪到 D-Bus 之前，消掉启动竞态 | 覆盖 0003/0005/0007 要解决的问题 |
| iio-sensor-proxy `!410` | 退出前先断 udev，避免重入 | ≈ 本地 0010 |
| hexagonrpc PR #31 | 可写 overlay + `registry/sns_reg_version`、`parsed_file_list.csv` | 部分覆盖 0001（路径不同，需核对） |

- 本地独有、上游没有对应 MR 的：0002（`sns_registry` 属性 shim）、0004（SSC 加速度
  轮询串行化）、0008（SSC 环境光串行化）、0009（光感发现错误上报）。

### 3.2 做法

1. 先做**在途补丁的验证者**：把本机的冷插回归（0007）和关闭顺序回归（0010 的测试）
   整理成可复用的测试，对 `!415`、`!414` 跑一遍，在 MR 里给出真机结果（Xiaomi Pad
   6 Pro，SSC/SLPI）。这比再发一份竞争实现更有价值。
2. 独有补丁按项目惯例提交：iio-sensor-proxy 走 GitLab MR，hexagonrpc 走 GitHub PR
   （仓库要求 sign-off）。commit message 去掉设备名和“从参考项目移植”的表述，改成
   通用现象 + 根因。
3. hexagonrpc 0001 与 PR #31 对比后决定：如果 #31 的 `registry/sns_reg_version` 能
   覆盖本机固件的父目录遍历路径，就撤掉 0001，只保留差异；否则在 #31 上补一条。
4. 上游合并后删本地补丁；再给 Fedora 提 `-Dssc-support=enabled`（或 bug/RFE），
   最终删掉 `liuqin-sensors` RPM 里自编的 iio-sensor-proxy。

### 3.3 验证

在 `fedora:45` 容器里按 `tools/build-liuqin-sensors-rpm.sh` 的方式构建并跑项目测试
（meson/ninja，用户态，不属于“内核/镜像”禁令）。需要 root + D-Bus 的 integration
test 在容器里用 `dbus-run-session`。

完成标准：独有补丁进上游；在途 MR 合并后本地补丁表里对应项删除；Fedora 包不再需要
自编二进制。

## 4. 音频

### 4.1 现状核对

7.4 已有、无需再发的：`ea6e98472c65`（sc8280xp per-DAI board data）、`1ad05292c0`
（SM8475 sndcard）、`685e462ce9` + `721d6331ad`（AudioReach Audio-IF TDM 后端）。
本机 E1–E5 就是这些的 backport。

7.4 仍然没有、需要上游化的：

| 项 | 本地提交 | 性质 |
|---|---|---|
| LPASS 宏时钟顺序 | `d5f2bb85f8ce` | 通用修复；7.4 用 `of_pm_clk_add_clks()`，按 DT 顺序 |
| WCD938x RX 中断无 regmap | `15f58933a7c6` | 通用修复，缺失会空指针 |
| CS35L41 `set_tdm_slot` | `5cdb20d25ff2` 的前半 | 通用能力；四个功放共用 TDM、各取一个 slot |
| sc8280xp 板级 TDM 策略 | `132280a4111a` | 板级数据，没有 in-tree user |
| AudioReach 老 TDM sink | `9e0bcbee04eb` | 7.4 只有 Audio-IF（`0x0700117c`），本机固件是 `0x0700100e` |
| CS35L41 校准加载 | `5cdb20d25ff2` 的后半 | 依赖 `strcmp(card->name, "Xiaomi-Pad-6-Pro")`，不能原样发 |

### 4.2 分批

**C1 通用修复（现在可以准备）**

- `ASoC: codecs: lpass-macro: keep the clock enable order with PM clocks`
- `ASoC: codecs: wcd938x: handle RX interrupts without a local regmap`
- `ASoC: codecs: cs35l41: honour the TDM receive slot mask`

每个补丁先对照 7.4 现状；如果 7.4 已经有等价修复（例如 q6apm capture 的
`e5e7f4c6`），就不发。注意 CS35L41 正在被人改（Dawid Wróbel 的 PLL 系列，
2026-12-07 v2），发之前看当天 list，避免冲突。

**C2 板级批（等 liuqin DTS）**

- sc8280xp 的 per-DAI 格式、逐 codec slot、`-ENOTSUPP` 容忍（E8）；
- audioreach 老 TDM sink（E9）；
- CS35L41 校准（E12）。这一项**先发 RFC，不发 patch**：把卡名判断换成 DT 属性
  （例如 `cirrus,calibration-firmware`）或 codec 侧通用机制，听 Cirrus/ASoC 维护者
  的意见；没有通用机制就不上游，留在下游。

**C3 非内核**

- `liuqin-speakers.m4` → `linux-msm/audioreach-topology` PR；
- UCM → `alsa-ucm-conf` MR；
- 生成的 `Xiaomi-Pad-6-Pro-tplg.bin` → `linux-firmware`（路径取决于最终 card name）。

### 4.3 判据

C1 进 `for-next`；C2 在板级 DTS 合并后进；C3 三个仓库各自合入，设备不再自带副本。
音频 review 周期通常长于面板，按“先通用、后板级”排。

风险：老 TDM 会被建议升级固件；板级数据没有 user 被拒；校准没有通用先例；C1 与
在途 CS35L41 系列撞车。

## 5. 依赖：板级 sm8475 / liuqin（单独立项）

主线没有 `sm8475.dtsi`，也没有 liuqin 的 DTS；kernel-ark 里 A 系列约 30 个驱动提交
（pinctrl SM8475、pd_mapper、ubwc、cpufreq、ufs、i2c、geni serial、remoteproc、
TEE 等）就是板级工程。它不解决，面板没有 in-tree user，音频板级数据无处落地，SLPI
的启动策略也没有 DT 载体。建议单独排期，本计划的面板 DTS 和音频 C2 都以它为前置。
在此之前不要把“板级没上游”当成驱动不能提交的理由：面板驱动和数据可以先走，参考
OnePlus 面板驱动本身上游时也没有 DTS user。

## 6. 验证与记录

- 内核：`checkpatch.pl --strict`、`get_maintainer.pl`；binding 用 CI 或上游 0-day；
  真机结论必须带 kernel-ark 提交号、SCC/镜像哈希和 dmesg 关键行。
- 用户态：容器内 meson test；iio-sensor-proxy 的 integration test 按项目 README 跑。
- 每条结论记录到对应 topic 分支的 commit message 或本文件的附录，不另开新文档。

## 7. 里程碑

| 里程碑 | 内容 | 预计（工作项，不含 review 等待） |
|---|---|---|
| M1 | 面板 P1/P2 发出 | 3–4 天 |
| M2 | 传感器在途 MR 验证结论 + 独有补丁发出 | 2–3 天 |
| M3 | 音频 C1 三个补丁发出 | 2–3 天 |
| M4（可选） | 板级 sm8475/liuqin 立项 | 另排 |

## 8. 需要你决定

1. 面板只发天马（建议），还是同时发 CSOT？后者没有本机实测。
2. 面板 compatible：`xiaomi,liuqin-tianma-nt36532`（建议，跟 elish 先例）还是
   `tianma,m81-36-02-0a`？
3. 传感器：接受“先去在途 MR 做验证/补测、只发独有补丁”（建议），还是坚持自己发
   全套？
4. 音频：先发 C1 三个通用修复（建议），还是等板级一起发？
5. 是否现在就把板级 sm8475/liuqin 上游化单独立项？它决定面板 DTS、音频 C2 和 SLPI
   的时间表。
6. 内核补丁的编译验证：接受“只 checkpatch + 靠上游 0-day”（最省事），还是在
   GitHub 上给 fork 加一个 `arm64 defconfig + W=1` 的 CI job？

## 附录：本次核实的事实与来源（2026-12-07）

| 事实 | 来源 |
|---|---|
| 本地上游树是 v7.4-rc6（`292ac9b693`） | `linux/` |
| NT36532 驱动 7.4-rc1 合入，只支持 `csot,ppc100hb1-1` | `47b823940e38`、`panel-novatek-nt36532.c`、`novatek,nt36532.yaml` |
| DSC 分片 flag 在 v7.3 | `ffa88de8dd`、`ce73a5db44` |
| 上游没有 sm8475.dtsi / liuqin DTS | `arch/arm64/boot/dts/qcom/` |
| elish 每面板一个 compatible、一个 DTS | `panel-novatek-nt36523.c`、`sm8250-xiaomi-elish-*.dts` |
| 7.4 的 sc8280xp per-DAI 数据、SM8475 sndcard、Audio-IF TDM | `ea6e98472c65`、`1ad05292c0`、`685e462ce9`、`721d6331ad` |
| LPASS/WCD938x 修复不在 7.4 | `sound/soc/codecs/lpass-*-macro.c`、`wcd-common.c` |
| DSI bonded PLL 修复仍被 revert | `4478432781`、`dsi_phy_7nm.c` 的 `pll_enable_cnt` |
| ktz8866 上游只有单芯片驱动 | `drivers/video/backlight/ktz8866.c` |
| iio-sensor-proxy master `ca0d5b08`，本机 pin `0085ddf8` | GitLab API；`device/sensors/sources.manifest` |
| 在途 MR `!414` `!415` `!410`，hexagonrpc PR #31 | `gitlab.freedesktop.org/hadess/iio-sensor-proxy`、`github.com/linux-msm/hexagonrpc` |
| lore 上没有任何 liuqin 补丁 | `lore.kernel.org/all/?q=liuqin`（无结果） |
| CS35L41 PLL 系列在途 | lore，2026-12-07 `20261207-work-cs35l41-pll-v2-*` |
