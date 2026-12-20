# 上游化状态与计划

状态：2026-12-20。上游基线为 `torvalds/linux` `master`（`1e61db4`，
2026-12-19，v7.4-rc7 之后）；设备日常内核为 `linux/liuqin-7.4-test`
（主线 + 有序设备补丁，待一次整机刷机验证）。kernel-ark 只作回退/参考。

## 规则

- 设备内核改动只在 `linux/liuqin-7.4-test`（有序覆盖主线）；整机改
  `xiaomipad-6pro-mainline`；kernel-ark 只作参考和回退。
- 上游只有 `torvalds/linux`。
- 本地完成 commit、patch、cover letter；push、发信、issue/PR 由用户执行。
- AI 不代签 `Signed-off-by`；提交者 review 后自行签名，cover letter 如实
  披露 AI 辅助和验证范围。

## 当前分支

| 分支 | 用途和状态 |
|---|---|
| `linux/master` | 跟随 `origin/master`（torvalds/linux），当前 `1e61db4` |
| `linux/liuqin-sm8475` | 板级草稿：`dt-bindings` + `sm8475.dtsi` + `liuqin (basic)` 共 3 个 commit；待编译和上机验证 |
| `linux/liuqin-7.4-test` | 设备日常内核：主线 RC + 有序设备补丁，CI 出内核 artifact 和 boot.7z，集成仓直接消费 |
| `kernel-ark/liuqin-fedora` | 回退内核与参考；基座 `fedora-7.3` / `kernel-7.3.8-0` |

## 板级与设备树

- 主线尚无完整的 SM8475 平台：没有 `sm8475.dtsi` 和 liuqin 板级 DTS，
  `qcom.yaml` 也没有 `qcom,sm8475`。
- SM8475 的 clock、PHY、UFS、sndcard 等驱动大多已在主线；可用
  `qcom,sm8450` / `sm8550` / `sc7280` fallback 的先用 fallback。
- 最小 SoC 前置：`qcom.yaml` + `sm8475.dtsi` + RPMH `LOW_SVS_L2` level；
  不新增 SM8475 pinctrl / pmic-glink 驱动。
- liuqin 天马 `m81_36_02_0a` 与 CSOT `m81_42_02_0b` 是同一商品名的两种面板：
  上游按每个面板一个 compatible、每个变体一个 DTS 组织；板级为 common dtsi
  + `-tianma.dts` / `-csot.dts`。不用 `panel_module=`、卡名或
  `saved_command_line` 分支。只有天马有本机实测。
- 板级布局：绑定 `xiaomi,liuqin-tianma-nt36532` 等 per-panel compatible，
  DTS 命名沿用 elish/beryllium 先例；触摸变体通过 `firmware-name` 区分。

## 7.4 测试树（现为日常内核分支）

`liuqin-7.4-test` 已重放到主线 RC（当前基座 `1e61db4`，v7.4-rc7 之后），
设备补丁以有序提交覆盖主线；CI 产出内核 artifact 和 boot.7z，集成仓直接
消费。kernel-ark 只作回退/参考。分支里的设备实现继续按主线框架收敛，再拆出
上游 commit；临时配置和下游实现不进入上游。

当前已知点：

- 日常构建使用 Fedora 生产配置（`liuqin.config` + `liuqin-fedora.config`）：
  显示链按模块加载（`SM_DISPCC_8450=m`、`DRM_PANEL_NOVATEK_NT36532=m`）、
  `DRM_SIMPLEDRM=y`、SELinux 开启；不再合并 `liuqin-test.config`。
- bonded dual-DSI PLL 要在 `vco_set_rate()`/`vco_prepare()` 的正确时机写
  `PLL_SYSTEM_MUXES`；pre-seed 只对 standalone PHY 生效。
- ABL 运行时根 compatible 是原厂 `qcom,cape-mtp`/`qcom,cape`/`qcom,mtp`；
  测试树保留 `qcom,cape` 的 UBWC/PD/cpufreq 表项，否则 `msm_mdss` probe 失败。
  在找到不依赖根 compatible 的路径前，主线板级 `xiaomi,liuqin` 不能在这条
  ABL 路径上直接启动。
- `sound/soc/qcom/sc8280xp.c` 和
  `drivers/gpu/drm/panel/panel-novatek-nt36532.c` 需按 7.4 主线重做，再拆
  上游 commit。

## 补丁判断

### 面板

主线已有 Novatek NT36532 基础驱动，但只支持 OnePlus 的 CSOT 面板；liuqin
需要新增天马 panel_desc、复位/init/PPS 和 compatible。先发驱动 + binding，
CSOT 没有本机实测不随首发；板级 DTS 依赖上面的 SoC 前置。

### 传感器

内核没有传感器驱动可上游：传感器在 ADSP 的 SSC 中，经 FastRPC 访问。可上游
的是 `hexagonrpc` 和 `iio-sensor-proxy` 用户态补丁。上游在途
MR/PR `!410`、`!414`、`!415` 和 hexagonrpc PR #31 已覆盖部分本地补丁；
先做验证和复用，只发独有补丁。

### 音频

7.4 已有 sc8280xp per-DAI 板级数据、SM8475 sndcard、AudioReach Audio-IF TDM
后端。值得继续评估的通用修复：

- LPASS 宏时钟顺序；
- WCD938x RX 中断在无 regmap 时的空指针防护；
- CS35L41 `set_tdm_slot` 的 TDM 槽位支持。

板级 TDM 策略、AudioReach 老 TDM sink、CS35L41 按卡名加载校准依赖 liuqin
DTS 或需重写为通用机制；topology、UCM、固件分别走各自上游仓库。

### 其他通用修复

- `wcd938x` RX follow-up：上游 `for-7.5` 已有 `eedf01508d86`（bound
  retries），需要时在此之上评估 follow-up。
- `ucsi glink`：上游 v3 `3/7` 已覆盖失败注册检查，做 review 和真机验证。
- `rtnetlink` 未命名 parent：先 HOLD，需抓到具体 parent 并确认主线可复现路径。
- 属于本地策略、不直接上游：QSEECOM/TEE、FPC1264、ktz8866 双芯片、SLPI
  模块参数、CS35L41 卡名选择、DSI bonded PLL 原样回退。

## 下一步

1. 推送 `linux/liuqin-7.4-test` 触发 `liuqin-kernel.yml`，确认内核 artifact
   和内核包产出；再跑集成仓 `fedora-rootfs`，一次刷机验证主线内核 + KDE
   Edition 用户态。
2. 在 `linux/liuqin-7.4-test` 上继续收敛设备实现（`sc8280xp.c`、面板驱动），
   并纳入邮件列表的在途改动（Iris2 CP_NON_PIXEL、wakeirq、pmic_glink/UCSI
   系列等）；每次发送前查 lore。
3. 完成 `linux/liuqin-sm8475` 的编译和上机验证，按板级前置补测试。
4. 传感器先参与在途 MR 验证；音频先发通用修复；每次发送前查 lore。
5. 未上机验证的结论只写“待验证”，状态同步到 `STATUS.zh-CN.md`。
