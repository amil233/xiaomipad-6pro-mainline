# 上游现状调查（2026-12-09）

这份文件回答一个问题：**我们准备发的补丁，邮件列表上是不是已经有人做了？**
方法是直接在 lore.kernel.org 上按主题查，再用 `b4` 取线程看结论；不靠记忆。

结论先行：

- 我们的设备补丁里，**6 个已经在上游**（或已被上游更好的实现取代），不要再发。
- **3 个别人正在做**（serial geni、SM8475 pinctrl/pmic-glink、Iris secure PAS），
  不要发竞争实现，去做验证或等合并。
- **约 8 个在 lore 上没有对应**，是真正可以发的候选。
- Camera 仍是 backlog，不在本次发送范围。

## 0. 怎么自己复查

```sh
export PATH="$HOME/.local/bin:$PATH"

# 1) 用浏览器/lore 搜索（最直接）
#    https://lore.kernel.org/all/?q=s:"关键词"

# 2) 用 b4 取线程（需要给 b4 一个可写的缓存目录）
export XDG_CACHE_HOME="$PWD/.b4cache"
b4 mbox -o out/b4survey <message-id>
b4 am   -o out/b4survey <message-id>     # 只取可应用的补丁
b4 review <message-id>                   # 本地检查
```

注意：

- `b4 mbox -o <dir>` 要求目录**已经存在**，否则报
  `FileNotFoundError`；先 `mkdir -p`。
- 默认缓存目录在 `~/.cache/b4`；如果不可写，用 `XDG_CACHE_HOME` 指到工作区。
- lore 对无浏览器特征头的请求会返回 403；用 `web_fetch`/浏览器访问，或用
  `b4`（它自己带合适的请求）。
- 搜索语法：`s:"精确短语"` 搜主题，`AND` 组合；搜不到不等于没人做，
  换关键词再试（补丁标题常被作者改写）。

## 1. 已经在上游：不要发

| 我们的提交 | 上游状态 | 依据 |
|---|---|---|
| `17918385a856` hci_qca IBS 复位 | **已合入** bluetooth-next `580b036260fe`（2026-12-04） | patchwork-bot 通知，作者 Birk Skyum，v3 |
| `d5f2bb85f8ce` lpass macro PM clock 顺序 | **被取代**：Ajay Kumar Nandam 的 5 补丁「manage clocks in runtime PM」已进 `for-7.5`，直接去掉 PM_CLK 依赖 | Mark Brown `b4-ty` 2026-11-17 |
| `6c96c3975fb5` dwc3 用户态 role switch | 上游 `drd.c` 已设 `allow_userspace_control = true` | `drivers/usb/dwc3/drd.c:522` |
| `07e96e37fe70` of/platform 只扫 reserved-memory | 上游已把遍历限制在 `/reserved-memory` | `drivers/of/platform.c` `of_platform_default_populate_init()` |
| `1c56593e607a` pmic_glink 容忍缺失 PDR | 上游已有 `pdr_available` 与「无 PDR 视为 UP」 | `drivers/soc/qcom/pmic_glink.c:257-261` |
| `283aabf6aa9c` / `7df4a9179e55` | stable 修复，已在主线 | `575c09d24b6b` / `393dc23e4104` |

处理：从待发列表删掉；kernel-ark 下次 rebase 时也不要再带。

## 2. 别人正在做：不要发竞争实现

| 我们的提交 | 在途工作 | 建议 |
|---|---|---|
| `5597420319a8` serial geni suspend 时屏蔽 IRQ | Praveen Talari（Qualcomm）`[PATCH] serial: qcom-geni: Clear pending IRQs while suspended`，2026-10-21，目前只有 sashiko 机器人 review | 我们的修法几乎相同。**不要另发**；上机验证他的补丁，在 list 上给 Tested-by/Review；如果他放弃再接手 |
| `b1f29f979cac` pinctrl SM8475 | Esteban Urrutia `[PATCH v2 0/4] Pinctrl support for SM8475`，2026-08-02，v2 后无合并（`pinctrl-sm8475.c` 不在 v7.4-rc6） | 不要发第二份驱动；在 v2 线程里 review/催进度，或提出基于他的版本补 DTS user |
| `1670c9583854` / pmic-glink SM8475 compatible | Esteban Urrutia `Support for pmic-glink in SM8475` v4，2026-08-29 | 同上；先确认他卡在哪，再决定是否接手 |
| Iris2 secure ARP 编码 | Vishnu Reddy `media: iris: Enable Secure PAS support with IOMMU managed by Linux`，v12（2026-11-25），仍在 review | 我们的 secure ARP 很可能要建在他的 PAS/IOMMU 框架上；先读 v12，别发重复的 secure memory 层 |

## 3. lore 上没有对应：可以发

| 我们的提交 | 主题 | 备注 |
|---|---|---|
| `b6e1a174a8c7` | ufs: qcom 支持 850 MHz unipro core clock | 主线只有 `case 403000000`，缺 850 MHz |
| `9200e1418c0d` | qcom-pon: warm PS_HOLD reset | lore 只有 U-Boot sysreset 版本，内核侧没有 |
| `145ac002bfc8` | msm-poweroff: 把 restart reason 写进 IMEM | 无对应 |
| `561f25f1aa58` | rtnetlink: 容忍未命名 parent device | 无对应；走 netdev，需单独一封 cover |
| `404e555e1932` | UCSI: 清 stale CCI ack，停止重发 PPM_RESET | lore 只有 `ucsi_acpi` 的 bug 报告，没有修复 |
| `88191a72bdf2` | UCSI glink: 注册失败保持 unregistered | 无对应 |
| `e5e7f4c69de1` | q6apm: capture 从 trigger 启动、串行化 teardown | 无对应；和 7.4 的 q6apm 清理不冲突，但要重放 |
| `5cdb20d` 前半 | cs35l41: `set_tdm_slot` | 无对应。Dawid Wróbel 正在改 cs35l41 的 PLL/`set_sysclk`（v2，2026-12-07），**同一文件、同一区域**，发之前先在他的线程里说一声，避免撞车 |
| `15f58933a7c6` | wcd938x: 无 regmap 时处理 RX IRQ | 无对应 |
| `2d501bc8ea45` | eUSB2 repeater（I2C 版） | 主线只有 SPMI 版 `phy-qcom-eusb2-repeater.c`；这是新驱动 + binding，需要 DT user |
| `8b9975962a0f` | Novatek NT36523 触摸驱动 | 无对应。注意主线已有 `panel-novatek-nt36523.c`（**显示面板**）和正在上游的 Mi Pad 5 Pro 5G 面板补丁；同名不同子系统，提交前应改名避免混淆 |
| `694dd1efda37` | HID: Nanosic WN8030 | 无对应 |

## 4. 还需要单独确认的

- `08fb529680ea` qmp-combo：DP PHY 在 AUX 前起来。上游有 `dp_aux_init` 回调，
  但「第一次 AUX 前必须 power_on」是否已修需要看 7.4 的 `dp_ctrl.c` 流程；
  先按 7.4 代码重写，再决定发不发。
- `928113c35385` drm/msm/dp：同样先对 7.4 现状。
- `1929dbd0cfdf` dsi `dsc_slice_per_pkt`：7.4 已有
  `MIPI_DSI_MODE_DSC_ALL_SLICES_IN_PKT`，按上游形状重做，不要发旧 API。
- `4a7fbdacffaa` bonded PLL：上游曾因非 bonded 回归 revert，先证明不回归。
- `132280a4111a` / `9e0bcbee04eb` / `5cdb20d` 后半：板级数据，
  依赖 liuqin DTS 和 card name，等板级系列。

## 5. 建议的发送顺序

1. **先做验证者**：serial geni（Praveen 的补丁）和 SM8475 pinctrl（Esteban 的 v2）。
   这两条只要上机结果，不需要我们发代码，最容易建立信用。
2. **发无争议的小修复**：UFS 850 MHz、qcom-pon、msm-poweroff、UCSI 两个、
   rtnetlink。每条一个 series，`checkpatch --strict` 干净，cover 写清 board 和测试。
3. **音频两个**：wcd938x RX IRQ、q6apm capture；cs35l41 `set_tdm_slot` 先和
   Dawid Wróbel 打招呼再发。
4. **新驱动最后**：eUSB2 I2C repeater、NT36523 触摸、WN8030。新驱动需要
   binding、DT user、维护者愿意接；准备周期最长。

## 6. 记录方式

每发一个系列，在本文件对应行补三件事：

- 日期和 Message-ID；
- 收到的 review 结论（接受 / 要改 / 拒绝）；
- 是否已进 next/上游，以及 kernel-ark 下游是否还要保留。
