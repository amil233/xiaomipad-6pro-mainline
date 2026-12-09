# 内核改动清单与上游化排序

状态：2026-12-07 起草，未执行。对象是 kernel-ark `liuqin-fedora` 上
**我们加的**设备改动；主线基准是工作区 `linux/`（`v7.4-rc6`，`292ac9b693`）。
本文只做分类、排序和提交建议，不代替 maintainer 的判断，也不代替真机验证。

> 发任何补丁之前先看
> [`UPSTREAM-SURVEY.zh-CN.md`](UPSTREAM-SURVEY.zh-CN.md)：2026-12-09 的
> lore 调查表明有 6 个改动已经在上游、3 个别人在做，剩下的才是候选。

> 硬约束来自工作区 `AGENTS.md`：不在本机编内核/镜像、不 push。本文里的
> “验证”指 `checkpatch`、`get_maintainer`、`git apply --check` 和 CI，
> 真机结论必须带 kernel-ark 提交号和日志。

## 0. 一页结论

- 分支上 93 个设备提交，按 `liuqin-migration.md` 的 A–F 系列组织；其中
  **约 15 个是 7.4 已有实现或稳定 backport，不要重发**。
- 真正适合先发的是**不依赖 liuqin DTS 的通用修复**：platform、USB、
  serial、UFS、rpmsg、pmic_glink、of/platform、net、GPU、audio codec。
- **板级 DTS 是最大的前置**：主线没有 `sm8475.dtsi`，也没有 liuqin DTS；
  面板、触控、音频板级数据、CS35L41 校准都以它为落点。
- 建议顺序：**先通用修复，再 SoC/新驱动，再 DTS/板级，最后大块/可选**
  （QSEECOM TEE、camera）。不要等 DTS 才发通用修复。
- 配置、CI、文档不属于内核上游；留在 kernel-ark。

## 1. 基准与方法

| 项 | 值 |
|---|---|
| 设备分支 | kernel-ark `liuqin-fedora`，`ef0a90b5026e` |
| 基线 | `fedora-7.3` = `b3d34039b375`（kernel-7.3.8-0） |
| 设备提交 | `3938189ca49e..886d49937e61`，93 个 |
| 主线基准 | `linux/` `v7.4-rc6`，`292ac9b693` |
| 迁移计划 | kernel-ark `liuqin-migration.md`（A–F 系列、文件、配置） |
| 重放记录 | kernel-ark `rebase-notes.txt`（7.3.8、孤儿快照、丢弃的 4 个提交） |

方法：

1. 用 `liuqin-migration.md` 的 A–F 系列给提交分组；
2. 对每个提交在 `linux/` 上跑 `git apply --check` 和
   `git apply --reverse --check`，先分“能干净应用 / 已存在 / 冲突”；
3. 对上游已有的实现，用 upstream commit id 和 `git log -S` 核对，不重发
   backport；
4. 对冲突项按“上游是否已有更好实现 / 是否板级数据 / 是否值得发”人工分类。

`git apply` 只能初筛：上下文漂移会让“已存在”的补丁也失败。下面标
“干净应用”的，仍需在发之前重放到 `v7.4-rc6` topic 分支再看一遍。

## 2. 已在上游 / 不要重发

| 本地提交 | 上游 | 说明 |
|---|---|---|
| `3cec2659483b` | `ea6e98472c65` | E1 sc8280xp per-DAI board data；本地是 backport |
| `19eb62f4feea` | `654d53e6901f` | E2 AIF MI2S/TDM；本地已 revert（`e21da0999e00`），不要发 |
| （7.3.8 已含） | `feb416ba626e` | E3 S24_LE 32-bit container |
| （7.3.8 已含） | `562b2cc2aa88` | E4 只断开自己的 mixer route |
| （7.3.8 已含） | `bd6e011c8121` | E5 q6dsp-lpass-clocks driver data |
| （7.3.8 已含） | `7f8dd07370f8` | 通用 headset jack helpers |
| （7.4 已有） | `0337b8129cf6` | E6 q6apm hw pointer 随 fragment queue 重置 |
| （7.4 已有） | `ef7062864c05` | E7 q6apm 回调在 probe data 就绪前 guard |
| `283aabf6aa9c` | `575c09d24b6b` | GMU shutdown idle check；stable backport |
| `7df4a9179e55` | `393dc23e4104` | GPU idle_time 记录；stable backport |
| `2eff15583f0c` 的基础 | `47b823940e38` | 上游 NT36532 驱动；本地只加 liuqin 面板数据 |
| `5605042f16ab` | `9e953732c3ed` | A19 SM8475 Gen3x1 PCIe0 PHY；DTS 引用，不是驱动补丁 |

注意：

- E1/E2/E3/E4/E5 的本地提交是 7.3 backport；上游 7.4 已有，重发会被拒。
- E2 本地已 revert，分支上不要把它当作待发补丁。
- `19eb62f4feea` 的 `rev=yes` 是“主线已有”，不是“待发”。
- 7.4 还有 `1ad05292c0`（SM8475 sndcard）、`685e462ce9`/`721d6331ad`
  （AudioReach TDM）等，和 E 系列重叠；发之前先 `git log -S` 对一遍。

## 3. 可以优先发的通用修复

这些改动不依赖 liuqin DTS，改动面小，最好先做。按子系统排，不代表
maintainer 的接收顺序。

| 本地提交 | 主题 | 文件 | 备注 |
|---|---|---|---|
| `5597420319a8` | serial: qcom-geni suspend 时保持 IRQ masked | `qcom_geni_serial.c` | 通用 bug；有明确 race 说明 |
| `77b7e73b3285` | i2c: qcom-geni 挂两个 SE power domain | `i2c-qcom-geni.c` | 通用；DT 已有多个 PD 时生效 |
| `b6e1a174a8c7` | ufs: qcom 支持 850 MHz unipro core clock | `ufs-qcom.c` | 通用；补一个频率 case |
| `92c8b6bdd44f` | rpmsg: glink 缓存 endpoint 之前的消息 | `qcom_glink_native.c` | 通用协议正确性 |
| `1c56593e607a` | pmic_glink: 容忍缺失的 PDR state | `pmic_glink.c` | 通用；固件不发布 PDR 时可用 |
| `404e555e1932` | UCSI: 清 stale CCI ack，停止重发 PPM_RESET | `ucsi.c` | 先和近期 UCSI 修复对账，避免撞车 |
| `88191a72bdf2` | UCSI glink: 注册失败保持 unregistered | `ucsi_glink.c` | 通用；错误路径 |
| `6c96c3975fb5` | dwc3: 允许用户态控制 role switch | `drd.c` | 需要确认上游是否接受“用户态控制”策略 |
| `08fb529680ea` | qmp-combo: DP PHY 在 AUX 前起来 | `phy-qcom-qmp-combo.c` | 先叠在 7.4 的 SM8475 支持上 |
| `9200e1418c0d` | qcom-pon: warm PS_HOLD reset | `qcom-pon.c` | 通用；reboot bootloader/recovery |
| `145ac002bfc8` | msm-poweroff: 把 restart reason 写进 IMEM | `msm-poweroff.c` | 通用；和 A21 配套 |
| `07e96e37fe70` | of/platform: 只 probe reserved-memory 里的 carveout | `of/platform.c` | 通用 bug；bootloader overlay 会踩 |
| `561f25f1aa58` | rtnetlink: 容忍未命名 parent device | `net/core/rtnetlink.c` | 通用 oops；`dev_name()` 返回 NULL |
| `17918385a856` | hci_qca: power off 后重置 IBS 状态 | `hci_qca.c` | 通用；控制器掉电后状态不同步 |
| `8bdcc19c516e` | drm/msm: 暴露 gpu_busy_percent | `msm_gpu.c` | ABI 新增，先问 DRM maintainer |
| `b065c4aeca31` | drm/msm: 大 submit 回退 vmalloc | `msm_gem_submit.c` | 通用；order-9 分配失败 |
| `9a17f7b5e398` | drm/msm/dpu: resume 恢复 core clock OPP vote | `dpu_kms.c` | 通用；runtime resume |
| `928113c35385` | drm/msm/dp: 第一次 AUX 前把 PHY 起来 | `dp_aux.c`/`dp_ctrl.c` | 和 7.4 的 DP 改动对账 |
| `d5f2bb85f8ce` | ASoC: lpass macro 保持 PM clock 顺序 | `lpass-*-macro.c` | 通用；顺序敏感的 clock gate |
| `5cdb20d25ff2` 前半 | ASoC: cs35l41 实现 `set_tdm_slot` | `cs35l41.c` | **拆开**；后半校准另议 |
| `15f58933a7c6` | ASoC: wcd938x 无 regmap 时处理 RX IRQ | `wcd-common.c` | 通用；空指针/错误返回 |
| `e5e7f4c69de1` | ASoC: q6apm capture 从 trigger 启动并串行化 teardown | `q6apm-dai.c`/`q6apm.c` | 通用；先看 7.4 的 q6apm 改动 |
| `ec62d2846415` | firmware: qcom scm QSEECOM app 加载/listener | `qcom_scm.c` | 通用，但和 D3 一起发更合理 |
| `4a45624b06e7` | soc: qcom mdt_loader 拼 split image | `mdt_loader.c` | 通用 helper；和 D1/D3 配套 |

### 3.1 SoC / 新驱动（需要 binding，可能需要 DTS user）

| 本地提交 | 主题 | 说明 |
|---|---|---|
| `b1f29f979cac` | pinctrl: qcom SM8475 TLMM | 新 SoC 支持；需要 `qcom,sm8450-tlmm.yaml` 扩展 |
| `1670c9583854` | pd_mapper: SM8475 + cape domains | 新 SoC/机器 ID；和 DTS 配套 |
| `c6e42f5ac4d5` | ubwc: 识别 cape machine | 机器 ID；和 DTS 配套 |
| `ea7461abc737` | cpufreq: blocklist SM8475 on cpufreq-dt | 小；和 DTS 配套 |
| `94debe3705e6` | serial: simple-framebuffer early console | 新 feature；对 bring-up 有用，review 可能较长 |
| `2d501bc8ea45` | phy: qcom I2C eUSB2 repeater | 新驱动 + binding；需要 DT user |
| `8b9975962a0f` | input: Novatek NT36523 | 新驱动；需要 binding + liuqin DTS |
| `694dd1efda37` | HID: Nanosic WN8030 | 新驱动；磁吸键盘；需要 binding |
| `87ee0d93b8d0` | tee: QSEECOM TEE | 大块新驱动；先 D1/D2，再和 TEE maintainer 谈 ABI |
| `bbfa21256604` | clk: camcc-sm8450 SM8475 PD | 和 camera 绑定；非目标可后放 |
| `7e9ceb985c78` | media: camss SM8475 capture | 相机非目标；可后放 |

## 4. 需要板级 / 重构 / 讨论后才能发

| 本地提交 | 主题 | 为什么不能直接发 |
|---|---|---|
| `18198c8c352c` | remoteproc: SLPI `auto_boot` 模块参数 | 上游可能更愿意用 DT/remoteproc 机制；先讨论 |
| `3e7d4681b61d` | battmgr: liuqin 电池/充电 | 绑定 "Liuqin based on ..." 字符串和 Xiaomi 路径；可改成通用 compatible，但需要 DTS |
| `d5b5dc5fccec` | a6xx: GMU HFI / hang recovery / RPMh votes | 三件事混在一个提交；先拆，和 7.4 已有 GMU 修复对账 |
| `f81e25734a5f` | dpu: 四 mixer / per-mixer split | 大；可能是通用 4-LM 支持，但 review 面大 |
| `1929dbd0cfdf` | dsi: `dsc_slice_per_pkt` | 7.4 已有 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`；按上游形状重做，不要发旧 API |
| `4a7fbdacffaa` | dsi: 重新应用 bonded PLL fix | 上游曾因非 bonded 回归 revert；本机只 bonded，需证明不回归，否则留下游 |
| `3470f3faef99` | ktz8866 双芯片镜像 | 文件作用域指针 + 镜像写；先重构成实例安全，或留下游 |
| `9e0bcbee04eb` | audioreach legacy TDM sink `0x0700100e` | 固件特定；上游 7.4 只有 Audio-IF；很可能建议升级固件 |
| `132280a4111a` | sc8280xp liuqin TDM board data | 板级数据；等 DTS/card name |
| `5cdb20d25ff2` 后半 | CS35L41 校准按卡名加载 | `strcmp(card->name, "Xiaomi-Pad-6-Pro")`；先发 RFC，改成 DT 属性/通用机制 |
| `b6da6c2a8ac6` 等 | audioreach TDM interface 配置/topology | 和 E9/固件绑定；等拓扑和 card name 稳定 |
| `eef29a1eec45` | misc: FPC1264 指纹 | 非目标；且是 OEM 用户态 ABI，不建议上游 |
| `8dfd62241bb5` | cs35l41 `FW_CS_DSP` namespace | 是 E11/E12 模块化后的编译修复，跟 E11/E12 一起处理 |

## 5. 不要上游：配置、CI、文档

| 项 | 原因 |
|---|---|
| `redhat/configs/custom-overrides/.../CONFIG_*` | Fedora 配置层，发行版策略 |
| `redhat/configs/liuqin-trim.*` | 设备裁剪，不是内核通用逻辑 |
| `.github/workflows/liuqin.yml` | 我们的 CI |
| `rebase-notes.txt`、`liuqin-migration.md` | 下游维护文档 |
| `arch/arm64/configs/*` | 配置，不是代码 |

## 6. 板级 DTS 是最大的前置

主线 `linux/` v7.4-rc6 里：

- `arch/arm64/boot/dts/qcom/sm8475.dtsi` **不存在**；
- `arch/arm64/boot/dts/qcom/sm8475-xiaomi-liuqin.dts` **不存在**；
- `sm8450.dtsi` 的 liuqin 追加（iris、mdss clock names、UART20 CTS/RTS、
  RPMH LOW_SVS_L2）也只在本地分支。

这意味着：

- 面板 B13、触控 C1、音频 E8/E9/E12、背光 B14、battmgr A23 都缺少
  in-tree user；
- 但**通用修复不需要等 DTS**；面板驱动也可以像上游 NT36532 一样先有驱动、
  后有 DTS；
- 板级工程应单独立项：`sm8475.dtsi` + `sm8450.dtsi` 追加 + liuqin DTS +
  `dt-bindings/arm` 的 board compatible（本地 `2fc525dbd1bc`）。

建议：

1. 先发通用修复，建立 review 关系；
2. 同时准备 DTS 系列（按 `sm8475.dtsi` → `sm8450` 追加 → liuqin DTS →
   binding 的顺序拆）；
3. DTS 合入后再发板级驱动/数据；
4. 不要为了“先上游内核”把 DTS 和驱动捆成一个巨大 series。

## 7. 建议批次

### Batch 0：准备

- 从 `linux/` `v7.4-rc6` 建 topic 分支；
- 丢弃第 2 节“已在上游”的重复项；
- 把 `5cdb20d` 拆成 `set_tdm_slot`（通用）和 calibration（板级 RFC）；
- 把 `d5b5dc5` 拆成 HFI / hang recovery / RPMh votes；
- `1929dbd` 按上游 `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT` 重写；
- 每个补丁先 `git apply --check`，失败的按“上游已有/需要重做”分类。

### Batch 1：通用修复（建议先发）

`5597420319a8`、`77b7e73b3285`、`b6e1a174a8c7`、`92c8b6bdd44f`、
`1c56593e607a`、`404e555e1932`、`88191a72bdf2`、`6c96c3975fb5`、
`08fb529680ea`、`9200e1418c0d`、`145ac002bfc8`、`07e96e37fe70`、
`561f25f1aa58`、`17918385a856`、`8bdcc19c516e`、`b065c4aeca31`、
`9a17f7b5e398`、`928113c35385`、`d5f2bb85f8ce`、`15f58933a7c6`、
`e5e7f4c69de1`（先看 7.4 q6apm）、`5cdb20d` 前半。

### Batch 2：SoC / 新驱动

`b1f29f979cac`、`1670c9583854`、`c6e42f5ac4d5`、`ea7461abc737`、
`94debe3705e6`、`2d501bc8ea45`、`8b9975962a0f`、`694dd1efda37`；
`ec62d2846415` + `4a45624b06e7` + `87ee0d93b8d0` 作为 QSEECOM 系列一起谈。

### Batch 3：DTS + 板级

DTS 系列；然后 `2eff15583f0c`（面板数据）、`132280a4111a`、
`9e0bcbee04eb`、`5cdb20d` 后半（RFC）、`3470f3faef99`、`3e7d4681b61d`、
`18198c8c352c`。

### Batch 4：大块/可选

`f81e25734a5f`、`1929dbd0cfdf`、`4a7fbdacffaa`、`bbfa21256604`、
`7e9ceb985c78`、`eef29a1eec45`（非目标，可不发）。

## 8. 每个补丁的提交规则

- 基于 `linux/` 的 topic 分支，不基于 kernel-ark；kernel-ark 只做下游验证。
- 一个 commit 只做一件事；配置和代码分开；配置不发上游。
- commit message：现象 → 根因 → 修法 → 验证；不要写“liuqin 需要”除非
  确实是板级数据。
- `Signed-off-by` 必须；`checkpatch.pl --strict` 跑过；`get_maintainer.pl`
  找收件人/仓库。
- 上游已有等价实现时，用 `git cherry-pick -x <upstream>`，不要发本地
  backport。
- 冲突时按上游当前实现重写，不要把 7.3 的形状硬搬到 7.4。
- 本机不编译内核；用 CI（或上游 0-day）验证编译，真机结论单独标注。

## 9. 风险与未决

- **DTS 缺失**：板级驱动没有 in-tree user，可能被要求等 DTS；通用修复不受影响。
- **音频固件特定**：legacy TDM sink（E9）很可能被建议升级固件；不要把它
  和通用 audio 修复捆在一起。
- **CS35L41 校准**：按卡名判断不可上游；先发 RFC，听 Cirrus/ASoC 意见。
- **TEE/QSEECOM**：ABI 和 access policy 需要 TEE maintainer 认可；D1/D2 可以
  先作为 helper 发，D3 单独谈。
- **面板**：Tianma/CSOT 选择和 compatible 还没定；先按
  [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) §2 的面板计划走。
- **B9/B11**：DSI 的旧形状/已 revert 补丁不要直接发；先和 DSI maintainer
  确认。

## 10. 立即可做的下一步

1. 从 `linux/` 建 `liuqin-upstream` topic 分支；
2. 按 Batch 1 生成 patch，`checkpatch --strict` + `get_maintainer`；
3. 先发 3–5 个最小、无依赖的修复（建议 serial、i2c、UFS、glink、
   of/platform），拿到第一批 review；
4. 同时整理 DTS series 的文件清单和 binding，不急着发；
5. 每合入一个，就在 kernel-ark 的下游提交上标“已上游”，避免下次 rebase
   重复携带。

配置/CI/文档继续留 kernel-ark；用户态计划见
[`UPSTREAM-USERSPACE.zh-CN.md`](UPSTREAM-USERSPACE.zh-CN.md)。
