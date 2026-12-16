# 上游化状态与计划

状态：2026-12-16。上游基线是 `torvalds/linux` `master`（`d74658b96e25`，
2026-12-15，v7.4-rc7 之后）。设备日常内核仍是 kernel-ark `liuqin-fedora`
（7.3.8 + Fedora 补丁 + 设备提交），**设备内核不等于上游树**。

本文件只保留当前结论、分支状态和下一步；带日期的详细分析、逐补丁审查和
历史决策都在 [`archive/`](archive/README.md)。

## 0. 边界与规则

- 设备内核改动只在 `kernel-ark/liuqin-fedora`；上游补丁只在 `linux/`；
  `xiaomipad-6pro-mainline` 只做整机装配。
- 上游只有 `torvalds/linux`；参考项目 `liuqin-fedora/` 不是上游。
- 不在本机编译内核/镜像；编译交给 GitHub Actions 或上游 0-day。
- 不执行 push、发信、issue/PR 等对外操作；本地 commit/patch 准备好后由用户执行。
- AI 不代签 `Signed-off-by`；提交者 review 后自行签名，cover letter 如实披露
  AI 辅助和验证范围。

## 1. 当前分支

| 分支 | 用途和状态 |
|---|---|
| `linux/master` | 跟随 `origin/master`，已同步到 `d74658b96e25`；只做上游基线 |
| `linux/liuqin-sm8475` | 板级草稿：`dt-bindings` + `sm8475.dtsi` + `liuqin (basic)` 共 3 个 commit；未发送，未编译/上机，不能直接当“已上游” |
| `linux/liuqin-7.4-test` | 7.4 全量 forward-port 测试树；本地 `2f414561ecf8`，含设备代码和测试 CI；用于编译/真机验证，不进入设备构建 |
| `kernel-ark/liuqin-fedora` | 设备在用内核；本地最新 `134e6c148fe1`（文档迁出提交），基座 `fedora-7.3` / `kernel-7.3.8-0` |
| 已归档分支 | `out/*`、`b4/wcd*`、`wcd-v2-ci`、`liuqin-dev`、`liuqin-sm8475-test`、`dsi-revert-fallback`、`old/*` 等已删除；git bundle 在 [`archive/2026-12-cleanup/`](../../archive/2026-12-cleanup/) |

kernel-ark 的 `origin/fedora-7.3` 已到 `989f71de8e9a`（2026-12-14）；
当前设备分支仍基于 `kernel-7.3.8-0`（`b3d34039b375`），升级基座是单独的
rebase 工作，不在本次清理范围。

## 2. 板级与设备树

- 主线目前没有完整的 SM8475 平台：没有 `sm8475.dtsi`、没有 liuqin 板级
  DTS，`qcom.yaml` 也没有 `qcom,sm8475`。
- SM8475 的 clock/PHY/UFS/sndcard 等驱动支持大多已在主线；可从
  `qcom,sm8450` / `sm8550` / `sc7280` fallback 的先用 fallback。
- 最小 SoC 前置是 `qcom.yaml` + `sm8475.dtsi` + RPMH `LOW_SVS_L2` level；
  **不需要**重发已在途且被否掉的 SM8475 pinctrl 或 pmic-glink 驱动系列。
- liuqin 面板有两块同商品名变体（天马 `m81_36_02_0a`、CSOT `m81_42_02_0b`），
  只有天马有本机；上游按“每个面板一个 compatible、每个变体一个 DTS”组织，
  板级是 common dtsi + `-tianma.dts` / `-csot.dts`。不要用 `panel_module=`
  参数、卡名或 `saved_command_line` 分支。
- 详细布局、绑定取值和提交顺序见
  [`archive/BOARD-SERIES.zh-CN.md`](archive/BOARD-SERIES.zh-CN.md)、
  [`archive/SM8475-PREREQ.zh-CN.md`](archive/SM8475-PREREQ.zh-CN.md)。

## 3. 上游补丁判断（当前有效结论）

### 面板

主线有 Novatek NT36532 基础驱动，但只支持 OnePlus 的 CSOT 面板；liuqin 需要
新增天马 panel_desc、复位/init/PPS 和 compatible。第一版只提交天马
（`xiaomi,liuqin-tianma-nt36532` + fallback `novatek,nt36532`），CSOT 没有
本机实测，不随首发。先做驱动 + binding；板级 DTS 依赖第 2 节的前置。

### 传感器

内核没有可上游的传感器驱动：传感器在 ADSP 的 SSC 中，经 FastRPC 访问。
可上游的是 `hexagonrpc` 和 `iio-sensor-proxy` 用户态补丁；在途 MR/PR
`!410`、`!414`、`!415` 和 hexagonrpc PR #31 已覆盖部分本地补丁。先做验证者、
复用在途工作，只发本地独有补丁；细节见
[`archive/UPSTREAM-USERSPACE.zh-CN.md`](archive/UPSTREAM-USERSPACE.zh-CN.md)。

### 音频

7.4 已有部分通用实现（sc8280xp per-DAI 板级数据、SM8475 sndcard、
AudioReach Audio-IF TDM 后端）。仍值得单独评估的是通用修复：

- LPASS 宏时钟顺序；
- WCD938x RX 中断读取（无 regmap 时不能空指针）；
- CS35L41 `set_tdm_slot` 的 TDM 槽位支持。

板级 TDM 策略、AudioReach 老 TDM sink、CS35L41 按卡名加载校准都依赖 liuqin
DTS 或需要重写成通用机制；topology / UCM / 固件分别走各自上游仓库。
细节见 [`archive/UPSTREAM.zh-CN.md`](archive/UPSTREAM.zh-CN.md)（归档的旧版
面板/传感器/音频详细计划）。

### 其他通用修复

- `wcd938x` RX interrupt follow-up：上游 `for-7.5` 已有
  `eedf01508d86`（bound retries），本地曾准备叠在它上面的 follow-up；
  分支已归档，继续与否按当前上游状态重新确认。
- `ucsi glink`：上游 v3 `3/7` 已包含相同的失败注册检查，不重复发送；
  后续是 review 和真机验证。
- `rtnetlink` 未命名 parent：`dev_name()` 为 NULL 的防护先 HOLD，需在设备上
  抓到具体 parent、确认是主线可复现路径后再决定。
- 已在上游或属于本地策略、不应直接发的条目（QSEECOM/TEE、FPC1264、ktz8866
  双芯片、SLPI 模块参数、CS35L41 卡名、DSI bonded PLL 原样回退等）见
  [`archive/UPSTREAM-KERNEL.zh-CN.md`](archive/UPSTREAM-KERNEL.zh-CN.md)。

## 4. 7.4 测试树（`linux/liuqin-7.4-test`）

目标：把 kernel-ark 7.3.8 上已验证的设备适配整批 3-way 应用到 7.4，一次编译、
装配 boot.img、上机验证，再从测试树拆出可上游的 commit。测试树允许临时配置、
下游实现和测试例外；上游树只取必要 hunk，不把测试树整棵当上游。

当前已知点：

- 测试配置必须让 `SM_DISPCC_8450=y`、`DRM_SIMPLEDRM=y`，否则面板不会 probe；
- bonded dual-DSI PLL 需要在正确时机写 `PLL_SYSTEM_MUXES`，不能照搬 7.3.8
  的 pre-seed，也不能把 7.4 原生修复原样回退；
- ABL 运行时根 compatible 是原厂 `qcom,cape-mtp`/`qcom,cape`/`qcom,mtp`，
  测试树必须保留 `qcom,cape` 的 UBWC/PD/cpufreq 表项，否则 `msm_mdss` probe
  失败；这与主线板级 `xiaomi,liuqin` 不兼容，已列入阻塞；
- `sound/soc/qcom/sc8280xp.c` 和
  `drivers/gpu/drm/panel/panel-novatek-nt36532.c` 仍是设备 fork 形态，拆上游
  commit 前必须按 7.4 主线重做（详见归档的 `CHANGE-REVIEW`）。

全量文件清单、审查和搬迁方法见
[`archive/7.4-FULL-PORT.zh-CN.md`](archive/7.4-FULL-PORT.zh-CN.md)、
[`archive/FULL-PORT-AUDIT.zh-CN.md`](archive/FULL-PORT-AUDIT.zh-CN.md)、
[`archive/CHANGE-REVIEW.zh-CN.md`](archive/CHANGE-REVIEW.zh-CN.md)、
[`archive/ABL-DTB-IDENTITY.zh-CN.md`](archive/ABL-DTB-IDENTITY.zh-CN.md)、
[`archive/DISPLAY-BONDED-PLL.zh-CN.md`](archive/DISPLAY-BONDED-PLL.zh-CN.md)。

## 5. 下一步

1. 推送（由用户执行）`kernel-ark/liuqin-fedora` 的本地提交，确认 7.3.8 设备
   内核 CI 仍能出产物；需要升级 Fedora 基座时另做 orphan 快照重放，不在本次
   整理中混入。
2. 推 `linux/liuqin-7.4-test` 触发 CI，上机验证 7.4 测试树；优先解决 ABL
   compatible 与测试树两处 fork 文件，再拆上游 commit。
3. 以 `linux/liuqin-sm8475` 的 3 个 commit 为草稿，按板级前置补测试和验证；
   先让 SoC/basic 板和显示路径可复核，再进入上游发送。
4. 按 `UPSTREAM` 第 3 节先参与在途传感器 MR/验证，音频先发通用修复；
   每一条发送前先查 lore，避免重复实现。
5. 所有未上机验证的结论只写“待验证”；状态变化同步更新
   [`STATUS.zh-CN.md`](STATUS.zh-CN.md)。
