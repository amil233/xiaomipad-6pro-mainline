# ABL 的机器身份与 qcom,cape 表项

记录日期：2026-12-13。结论：在这条 ABL 启动链上，内核看不到主线板级
root compatible；`qcom,cape`/`qcom,sm8475` 的 UBWC/PD/cpufreq 表项是必要
的设备 delta，不能和 7.4 的 boot DTB 装配一起删掉。

## 现象

7.4 测试内核在 liuqin 上黑屏、只有背光，BusyBox 可用。dmesg：

```
Couldn't find UBWC config data for this platform!
msm-mdss ae00000.display-subsystem: probe with driver msm-mdds failed with error -22
```

`/proc/device-tree/compatible` 仍然是原厂机器：

```
qcom,cape-mtp
qcom,cape
qcom,mtp
```

面板、DSI PHY 和背光都没有坏。`msm_mdss_init()` 在
`qcom_ubwc_config_get_data()` 查不到机器配置时返回 `-EINVAL`，所以 DPU、DSI
和面板节点从未被创建，后面的 PHY 时序根本没有机会执行。

## 原因

`qcom_ubwc_config_get_data()` 和 `qcom_pd_mapper` 用
`of_machine_get_match_data()` 读**根节点 compatible**。主线板级 DTS 写的是：

```
compatible = "xiaomi,liuqin", "qcom,sm8475", "qcom,sm8450";
```

但 ABL 最终交给内核的 DTB 根 compatible 是原厂的 `qcom,cape-mtp`/
`qcom,cape`/`qcom,mtp`。主线的 UBWC/PD 表里没有 `qcom,cape`，于是查表失败。

## 试过的 boot DTB 装配

1. `ABL_DTB02_IDS=0`（原有设置）：boot.img 里的 DTB 是主线板级 DTB，但
   运行时根 compatible 仍是 `qcom,cape-mtp`，说明 ABL 回落到它自己的 base
   DTB。
2. `ABL_DTB02_IDS=1`，只镜像 ABL 选择 ID，保留主线 `model`/`compatible`
   （`7fdfcf8`）：运行时仍是原厂 compatible，ABL 没有接受这棵 DTB 作为 base。
3. `ABL_DTB02_IDS=1`，把 compatible 做成 stock + 主线的并集，stock 值在前
   （`533c89f`，生成 `qcom,capep`, `xiaomi,liuqin`, `qcom,sm8475`,
   `qcom,sm8450`）：运行时仍是原厂 compatible。
4. 为上述实验补的 stock dtb 路径和断言（`b60f967`、`c7a2d8e`）只让构建
   通过，不改变运行时结果。

结论：ABL 的私有 DT 选择检查不接受我们的 DTB 作为 base，无论 compatible
是替换、保留还是追加。这个检查在读不到的 Xiaomi-private 代码里，公开的
Qualcomm 参考代码无法解释。

## 当前决定

- Linux 恢复 `a6f310d` 的机器表项：
  - `drivers/soc/qcom/ubwc_config.c`
  - `drivers/soc/qcom/qcom_pd_mapper.c`
  - `drivers/cpufreq/cpufreq-dt-platdev.c`
- 集成仓的 DTB 身份实验回退到 `d4793ca` 的 `ABL_DTB02_IDS=0`。
- 面板/PHY 的上游补丁（`98d6f99`，只对 bonded 取消 PLL bias 预置计数、
  standalone 保持 7.4 原样）与这个问题无关，仍然是可提交的 15 行改动。
- 不再用“删表项 + 改 boot DTB”的方式验证显示；除非改原厂 ABL/dtbo，或
  找到不依赖根 compatible 的机器匹配。

## 证据与提交

| 提交 | 作用 |
|---|---|
| `a6f310d` | 为 stock `qcom,cape` 增加 UBWC/PD/cpufreq 表项，面板点亮 |
| `a02f8ba` | 删除这些表项，配合 stock DTB 时黑屏 |
| `4e69767` | 恢复表项（本次回退） |
| `7fdfcf8`、`b60f967`、`c7a2d8e`、`533c89f` | boot DTB 身份装配实验，全部未改变运行时结果 |
| `d4793ca`、`8740ad0` | 集成仓回退点 |

复现组合：

- `a02f8ba` + 旧 boot.img（stock DTB）→ 黑屏，`msm-mdss` `-22`；
- `5067c58`/`a6f310d`（带表项）+ 同一 boot.img → 面板正常。

## 后续可选（未做）

- 修改原厂 dtbo/ABL，让主线 DTB 真正作为 base（风险高，不在本仓库范围）。
- 板级 DTS 增加一个内核可匹配的锚点节点，并改 UBWC/PD 驱动去读它（不是
  当前上游形态）。
- 与 Qualcomm/Xiaomi 确认 ABL 的 DT 选择路径，或绕过 ABL 的 DTB 选择。
