# 上游化状态与计划

状态：2026-12-24。上游基线为 `torvalds/linux` `master`（`87b69755`，
Linux 7.4，2026-12-20）。7.4 设备测试线 `linux/liuqin-7.4-test` 暂停日常化，
实机回到 Fedora `kernel-ark` 的 7.3 LTS 稳定线：设备分支 `liuqin-fedora` 已从
`kernel-7.3.8-0` 重放到 `kernel-7.3.11-0`，等待 CI 与实机验证。

## 规则

- 当前设备内核改动在 `kernel-ark/liuqin-fedora`（7.3 LTS 回退线）；
  `linux/liuqin-7.4-test` 暂停，保留为 7.4 测试线；整机改在
  `xiaomipad-6pro-mainline`。
- 上游仓库为 `torvalds/linux`。
- 本地完成 commit、patch、cover letter；push、发信、issue/PR 由用户执行。
- `Signed-off-by` 由提交者本人在 review 后签署；AI 辅助内容和验证范围在
  cover letter 中如实披露。

## 当前分支

| 分支 | 用途和状态 |
|---|---|
| `linux/master` | 跟随 `origin/master`（torvalds/linux），当前 v7.4 `87b69755` |
| `linux/liuqin-sm8475` | 板级草稿：`dt-bindings` + `sm8475.dtsi` + `liuqin (basic)` 共 3 个 commit |
| `linux/liuqin-7.4-test` | 暂停的 7.4 测试线：Linux 7.4 + 有序设备补丁，含 UFS PHY 恢复修复；保留作后续重新评估 |
| `kernel-ark/liuqin-fedora` | 当前目标日常内核与回退线；基座 `fedora-7.3` / `kernel-7.3.11-0`，孤儿快照，CI 产出 Image、dtb 和模块树 |

## 板级与设备树

- SM8475 平台支持以 `qcom.yaml`、`sm8475.dtsi` 和 liuqin 板级 DTS 维护；当前
  上游基线为 Linux 7.4。
- SM8475 的 clock、PHY、UFS、sndcard 等采用主线驱动；共享块使用
  `qcom,sm8450` / `sm8550` / `sc7280` fallback。
- 最小 SoC 前置：`qcom.yaml` + `sm8475.dtsi` + RPMH `LOW_SVS_L2` level；
  pinctrl 和 pmic-glink 使用 SM8450 fallback。
- 本机面板为 Tianma `m81_36_02_0a`；驱动、binding 和板级 DTS 采用
  `xiaomi,liuqin-tianma-nt36532` compatible；触摸固件通过 `firmware-name`
  区分。
- 上游按 per-panel compatible 和板级 DTS 组织；本机板级 DTS 覆盖 Tianma 面板。

## 7.4 测试树（暂停）

2026-12-24 起暂停 7.4 日常化，回到 7.3 LTS 稳定线。7.4 树上已验证的 UFS PHY
恢复修复（`8e9ccb194afc`、`e2cc4662d4a7`）保留在该分支；由于 7.4 日常使用还
出现系统卡死、面板黑屏/花屏和 telnet 不可达等更广泛的不稳定症状，7.3 回退
分支暂不重放这两个提交，待有更充分的验证证据后再评估。

`liuqin-7.4-test` 已重放到主线 `v7.4`（基座 `87b69755`），设备补丁以有序提交
覆盖主线；CI 产出内核 artifact 和 `boot.7z`，集成仓直接消费。上游提交从该分支
拆分；临时配置和下游实现保留在本地分支。

当前已知点：

- 日常构建使用 Fedora 生产配置（`liuqin.config` + `liuqin-fedora.config`）：
  显示链按模块加载（`SM_DISPCC_8450=m`、`DRM_PANEL_NOVATEK_NT36532=m`）、
  `DRM_SIMPLEDRM=y`、SELinux 开启。
- bonded dual-DSI PLL 在 `vco_set_rate()`/`vco_prepare()` 的正确时机写
  `PLL_SYSTEM_MUXES`；pre-seed 只对 standalone PHY 生效。
- 集成仓 boot 装配按 ABL 运行时根 compatible 合并 stock/mainline 根；测试树
  在 UBWC/PD/cpufreq 保留 `qcom,cape` 表项，实机点亮验证通过。上游板级继续使用
  标准 compatible。
- `sound/soc/qcom/sc8280xp.c` 和
  `drivers/gpu/drm/panel/panel-novatek-nt36532.c` 已按 7.4 主线框架重做，
  面板支持 Tianma 变体。
- 视频采用 7.4 主线 iris 方案，保留 SM8450 平台数据。

## 补丁判断

### 面板

主线提供 OnePlus 的 Novatek NT36532 支持；本机新增 Tianma `m81_36_02_0a`
panel_desc、复位/init/PPS 和 compatible。驱动、binding 和板级 DTS 已按 7.4
主线框架接入 Tianma 面板。

### 传感器

传感器位于 ADSP 的 SSC 中，经 FastRPC 访问；上游工作集中在 `hexagonrpc` 和
`iio-sensor-proxy` 用户态补丁。上游 MR/PR `!410`、`!414`、`!415` 和
hexagonrpc PR #31 已覆盖部分本地补丁；后续验证并复用独有补丁。

### 音频

7.4 已有 sc8280xp per-DAI 板级数据、SM8475 sndcard、AudioReach Audio-IF TDM
后端。已识别并纳入评估的通用修复：

- LPASS 宏时钟顺序；
- WCD938x RX 中断在 regmap 提供前的空指针防护；
- CS35L41 `set_tdm_slot` 的 TDM 槽位支持。

板级 TDM 策略、AudioReach 老 TDM sink、CS35L41 按卡名加载校准依赖 liuqin
DTS 或通用机制；topology、UCM、固件分别走各自上游仓库。

### 其他通用修复

- `wcd938x` RX follow-up：上游 `for-7.5` 包含 `eedf01508d86`（bound
  retries），在此之上评估 follow-up。
- `ucsi glink`：上游 v3 `3/7` 覆盖注册校验，继续做 review 和实机验证。
- `rtnetlink` parent 名称排查：采集具体 parent，并在主线复现。
- 本地维护项：QSEECOM/TEE、Xiaomi 电池/PD 认证、SLPI `auto_boot` 参数、
  CS35L41 按卡名加载校准、本机 earlycon/启动调试参数。

## 下一步

1. 推送 `kernel-ark` 的 `liuqin-fedora` 分支，等待 `liuqin.yml` 成功产出
   Image、dtb 和模块树；再触发集成仓 `fedora-rootfs`，生成 7.3.11 的 `boot.7z`
   和 `rootfs.7z`，实机验证回退。
2. 7.3 稳定后，再决定是否重新开启 `linux/liuqin-7.4-test` 的日常化和调查
   卡死、面板黑屏/花屏、telnet 不可达；UFS 恢复修复在 7.3 上的重放暂缓。
3. 完成 `linux/liuqin-sm8475` 的编译和上机验证，补充板级前置测试。
4. 传感器参与在途 MR 验证；音频先发通用修复；每次发送前查 lore。
5. 结论以实机验证结果为准，并同步到 `STATUS.zh-CN.md`。
