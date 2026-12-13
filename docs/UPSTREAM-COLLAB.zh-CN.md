# liuqin 上游协作图（2026-12-12）

结论先放前面：

- lore 上没有 liuqin 专属 series（搜 `liuqin` 无结果），板级支持我们是第一份；
- 但 SM8475 的**平台零件**和**小米平板/CS35L41** 已经有人在做，很多已合并；
- 不要重写这些零件；先 b4 取他们的版本，能复用就复用，不能复用就在他们的
  实现上补 liuqin 差异。

## 1. 人和系列

| 人 | 在做什么 | 状态/怎么用 |
|---|---|---|
| Esteban Urrutia | SM8475 pinctrl v2、pmic-glink v4、QMP USB/PCIe PHY、SM8475 sndcard、SM8450 QoL/IPA | pinctrl v2 被 Konrad 认为不必要；pmic-glink v4 是 binding fallback；PHY/sndcard 部分已合并 |
| Danila Tikhonov | 早期 SM8475 pinctrl、UFS/PCIe PHY、`sm8475.dtsi` 来源 | 用他的 early 数据做参考；pinctrl 不单独发 |
| Vladyslav Tymoshchuk | pmic_glink/ucsi v3（2026-12-11） | **直接用 v3**，我们的 ucsi 最小补丁不再发 |
| Junjie Cao | upstream NT36532 panel driver | 已进主线；liuqin 面板数据在它上面加，不要另起驱动 |
| Dawid Wróbel | Xiaomi Mi Pad 5 Pro 5G（SM8250）NT36523 面板 + CS35L41 TDM/PLL | 小米平板同类工作；CS35L41 PLL v2 可复用 |
| Pengyu Luo | KTZ8866 双芯片/背光改进 | 双芯片系列未合并；liuqin 只有一颗，用主线 ktz8866，不搬全局指针 hack |
| Jiekai He | DPU/DSI dual-DSI、C-PHY、lane config | liuqin 是 D-PHY dual-DSI，不能直接套；但 dual-DSI 方向要跟 |
| Konrad Dybcio / Krzysztof / Bjorn | review | pinctrl 不必要、pmic-glink fallback、DT binding 规则 |

## 2. 具体决策

### 直接复用/等待

- **UCSI/pmic_glink**：Vladyslav v3 已包含 `ucsi_register()` 失败检查；
  我们的 `ucsi-glink-failed-registration` 不再发。
- **pinctrl**：Esteban v2 不必要；liuqin 用 `qcom,sm8450-tlmm`。
- **pmic-glink binding**：Esteban v4 只是 fallback；board 先用
  `qcom,sm8450-pmic-glink`，v4 合并后再加专用 compatible。
- **PCIe/USB PHY**：主线已有 `qcom,sm8475-qmp-gen3x1-pcie-phy` 和
  `qcom,sm8475-qmp-usb3-dp-phy`；用主线，不搬 fork 的 SM8550 表修改。
- **NT36532 面板**：主线已有 Junjie 的驱动；liuqin 只加 Tianma/CSOT 数据，
  不新写驱动。面板选择最终用 compatible/变体 DTS，不用 module 参数。
- **CS35L41**：Dawid 的 PLL v2 可复用；TDM mask/校准仍是 liuqin 特有，
  在他的 PLL 基础上补。
- **hci_qca IBS**：主线/bluetooth-next 已有等价实现；不要再发。
- **ktz8866**：主线有单芯片驱动；liuqin 只有一颗，不搬双芯片全局指针。

### 需要自己补，但先看他们的实现

- **SM8475 SoC DTS**：没有现成 series；`sm8475.dtsi` 的来源是 Danila/旧
  liuqin 树，提交前确认 provenance。
- **PD mapper / UBWC / cpufreq**：没有 SM8475 专属 series；可以用
  `qcom,sm8450` fallback，或补 2–4 行显式条目。
- **UFS 850 / earlycon-simplefb / rpmsg / remoteproc**：没有直接 series；
  先保留在测试树，等有 upstream 形状再拆。
- **NT36523 touch / nanosic / FPC1264**：lore 没有对应 upstream 驱动；
  这部分是真正需要自己写/清理的。
- **liuqin board DTS**：没有别人做；我们是第一份，按 board-series 文档拆
  天马/CSOT 变体。

## 3. 每次动手前的检查

```sh
# 取完整 thread
b4 mbox -o /tmp/thread <lore-message-id>
# 看有没有人已经发过
# https://lore.kernel.org/all/?q=sm8475
# https://lore.kernel.org/all/?q=%22NT36532%22
# https://lore.kernel.org/all/?q=%22CS35L41%22+TDM
# https://lore.kernel.org/all/?q=%22qseecom%22
```

- 先看 maintainer 的 review 结论（例如 Konrad 对 pinctrl 的判断）；
- 先看有没有 merged commit（`git log --grep` / `git log -S`）；
- 能 backport 就 backport，不把 7.3.8 的实现硬搬到 7.4；
- 只有 liuqin 特有的差异才写成我们自己的 commit；
- 把“参考了谁的哪个版本”写进 commit message/cover，方便 review。

## 4. 参考链接

- Esteban pinctrl v2：<https://lore.kernel.org/all/20260802-sm8475-tlmm-v2-0-a93e1d1cb53b@proton.me/>
- Esteban pmic-glink v4：<https://lore.kernel.org/all/20260829-sm8475-pmic-glink-v4-1-0c646c835f7b@proton.me/>
- Vladyslav pmic_glink/ucsi v3：<https://lore.kernel.org/all/20261211161608.1773-1-tvlad744@gmail.com/>
- Junjie NT36532 v3：<https://lore.kernel.org/all/20260804073419.84727-1-junjie.cao@linux.dev/>
- Dawid Mi Pad 5 Pro 5G v5：<https://lore.kernel.org/all/20261207-sm8250-xiaomi-enuma-v5-0-6cac04b7cb58@dawidwrobel.com/>
- Dawid CS35L41 PLL v2：<https://lore.kernel.org/all/20261207-work-cs35l41-pll-v2-v2-0-da06f19d6e5c@dawidwrobel.com/>
- Jiekai dual-DSI v4：<https://lore.kernel.org/all/010601a2546fda37-79377757-e4fa-4931-ac42-0ddf83c7dbbc-000000@ap-northeast-1.amazonses.com/>
- Pengyu KTZ8866 双芯片：<https://lore.kernel.org/all/20250407095119.588920-1-mitltlatltl@gmail.com/>

## 5. 测试树例外的跟进状态（2026-12-12）

| 项 | 上游/邮件列表状态 | 动作 |
|---|---|---|
| E8 `sc8280xp` liuqin TDM 机器数据 | 没有 liuqin TDM series；只有 Dawid 的 CS35L41 PLL（不是 TDM） | 从 7.4 `sc8280xp.c` 出发，只加 liuqin TDM hunk，保留 `snd_init`/`nord_snd_init` |
| E9 legacy TDM sink `0x0700100e` | lore 搜 `0x0700100e`/`legacy TDM` 无结果；7.4 只有 Audio-IF 路径 | 单独做 E9，不混进 E8；等有固件/实测再发 |
| NT36532 liuqin 面板 | 主线已有 Junjie Cao 的 NT36532 v3；没有 liuqin series | 以主线驱动为 base，加 Tianma/CSOT panel data，删 module 参数 |
| bonded DSI PLL mux | Xu Qianhui v3，Dmitry Reviewed-by，Jianfeng Liu Tested-by；v7.3.8/7.4 均未合并（回退在 v7.3-rc1） | 测试树改为“每次 bias 使能都写 mux”，保留 disable 侧 refcount；可作为 v3 的替代/补充发上游 |

这三项都不需要等别人先发；但每次重做前重新查一遍 lore，防止期间有人提交。
