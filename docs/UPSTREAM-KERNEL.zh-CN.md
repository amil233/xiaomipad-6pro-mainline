# 内核补丁上游评估

从 kernel-ark 的 7.3.8 分支导出了 93 个提交。去掉 Fedora 配置、CI 和文档，
剩下的是三类东西：主线也用得上的缺陷修复、liuqin 平台启用、只对这台机器
有意义的本地策略。上游只对第一类感兴趣，第二类要先有设备树，第三类不发。

判断依据是当前 `linux` 主线（7.4-rc6 之后）。导出的提交基于 7.3.8，不少在
7.4 已经改过形状或者被修掉；“能 apply”不代表还对，逐条读过代码才作数。

## 值得先发

**`ASoC: wcd938x` RX 中断的空指针。** `wcd_interrupt_callback()` 拿到
`dev_get_regmap()` 的结果就直接 `regmap_read()`，而 WCD938x 的 RX 半是
SoundWire 从设备，没有自己的 regmap。任何用这颗 codec 的机器都能踩到，和
liuqin 无关。回调的返回值在 `soundwire/bus.c` 里被丢掉，所以把
`IRQ_HANDLED` 改成 0 不会影响别的平台；另一个调用者 pm4125 有 regmap，
走不到新分支。这条不需要设备树，也不需要新绑定。

**`usb: typec: ucsi: glink` 注册失败后状态不对。** 注册失败时
`ucsi_registered` 仍被置真，下一次 PDR 事件会去 unregister 一个并没有注册
成功的实例。错误路径修复，所有用 pmic-glink 的 UCSI 机器都受影响，改动很小。

**`net: rtnetlink` 未命名的 parent 设备。** `dev_name()` 可以返回 NULL，
`nla_put_string()` 随后对它做 `strlen`。这是网络核心的缺陷，接口转储就能
触发。发给 netdev，单独一封，别和 qcom 的东西放在一起。

## 要证据，或者要系列

`ucsi` 清 stale CCI ack 和 `q6apm` capture from trigger 都改在公共路径上：
前者动所有 UCSI 平台的复位流程，后者改 q6apm 的 prepare/trigger 时序。不是
不能发，而是要先说清楚复现条件和“为什么别的平台不会回归”，否则维护者只能
保守拒绝。`gpu_busy_percent` 是新增的 sysfs ABI，得先问 DRM 维护者要不要。

其余和 SM8475 有关的都属于同一件事：**没有 liuqin 的设备树，就没有使用者。**
pinctrl、pd_mapper、ubwc、cpufreq、UFS 850、PCIe PHY、面板描述、触摸、
CS35L41 的 TDM、AudioReach 的 legacy TDM、电池、相机，全部卡在这里。

UFS 850 是最清楚的例子：主线的 `sm8450.dtsi` 把 unipro core clk 定在
75–300 MHz，850 MHz 只出现在我们自己的 `sm8475.dtsi` 里。补丁本身没问题，
问题是它单独发出去时，维护者会问“谁的控制器跑 850”。

## 不该发

已经在上游：`hci_qca` 的 IBS 复位已进 bluetooth-next；`of/platform` 的
reserved-memory、`pmic_glink` 的 PDR 处理、`dwc3` 的用户态 role switch、
`i2c-geni` 的双电源域、两个 GPU stable 修复、`sc8280xp` 的 per-DAI 数据、
`audioreach` 的 S24 容器，主线都已有等价实现。`lpass` 的 PM clock 顺序被
`for-7.5` 的 runtime PM 系列取代，继续维护只会和上游分叉。

别人在发：`serial: qcom-geni` 的挂起 IRQ、SM8475 的 pinctrl 和 pmic-glink
compatible 都有人在推。去验证、去 review，比再发一份有用。

本地策略：QSEECOM TEE 是另一个子系统，QSEECOM 的 ABI 和安全模型要单独谈；
FPC1264 是 OEM 用户态接口；ktz8866 的双芯片靠文件作用域指针镜像寄存器，
在驱动模型里站不住；SLPI 用模块参数控制启动时机，把策略放进了驱动；CS35L41
按卡名加载校准，上游不会接受这种写法。这些要么重写成通用机制，要么留在
下游。

DSI 的 bonded PLL 修复另说：上游明确 revert 过它，因为影响了非 bonded 平台。
要重新发，得先证明两组平台都不回归。

## 上游会怎么看待 liuqin

主线已经有 SM8475 的驱动支持——clock、PHY、音频的 compatible 都在，缺的是
SoC 描述和这块板的 DTS。所以入口是设备树，不是驱动补丁。

参考现有的做法：SM8550 的小米平板系列、SM8450 的 HDK 和 Xperia 板，都是先
把板级 DTS 发出来，驱动只补通用的部分，板级差异留在 DTS。liuqin 也应该这样
组织：一块板一个 DTS，能复用 `sm8450.dtsi` 就不新增 SoC 文件，确实不同的
地方再单独说。

两条原则决定补丁能不能被收：驱动里不能按机器名或者卡名分支；硬件差异要能从
DTS 表达出来。这和“有没有使用者”是同一件事。

## 现在做的

先把 `wcd938x` 这一条按主线的写法整理、发出去。它不依赖设备树，也能让
维护者看到我们确实在修公共代码，而不是只发板级支持。

同时开始 liuqin 的设备树工作：先确定是复用 `sm8450.dtsi` 加板级覆盖，还是
需要单独的 SoC 文件；这个决定会影响 UFS 850、PCIe PHY、面板和音频板级数据
怎么组织。
