# bonded dual-DSI 黑屏：PLL_SYSTEM_MUXES 的写入位置

## 现象

7.4 测试内核启动后，面板先显示 bootloader 留下的画面，DRM 接管后画面
消失，背光仍然亮着；7.3.8（kernel-ark `liuqin-fedora`）同一台机器正常。

现象和 7.3.8 加 `4a7fbdacffaa` 之前完全一样，所以先怀疑 DSI PHY 的
bonded PLL 修复被 7.4 port 弄丢了。

## 结论

测试树当前只有一处显示代码和 7.3.8 不同：`dsi_pll_enable_pll_bias()` 在
引用计数非零时提前返回，`PLL_SYSTEM_MUXES` 因此只可能在
`dsi_7nm_phy_enable()` 里被写一次，而那一次写在 PHY 上电序列里太早。

7.3.8 的可用版本在**每次** bias 使能时都重写 `PLL_SYSTEM_MUXES = 0xc0`，
引用计数只用来阻止 disable 侧提前断电。

## 证据一：文件差异只有这一处

把 7.3.8 工作树（`kernel-ark/liuqin-fedora`）和测试树
（`linux/liuqin-7.4-test`）的 `dsi_phy_7nm.c` 对比，除 7.4 的
`devm_kzalloc_obj()` API 改名外，只剩：

- `dsi_pll_enable_pll_bias()`：工作版无条件 `pll_enable_cnt++` 并写
  `CNTRL_0` + `PLL_SYSTEM_MUXES`；测试树在 `cnt != 0` 时直接返回。
- `dsi_7nm_phy_enable()`：测试树把 `pll_enable_cnt = 1` 并把
  `PLL_SYSTEM_MUXES = 0xc0` 挪到了 CTRL_0 上电写旁边。
- `dsi_7nm_phy_disable()`：测试树把 `pll_enable_cnt = 0`。
- `dsi_phy.h` 多一个只给上面三处用的 `pll_data`。

DPU 的四个 mixer / CRTC 尺寸、DSC slice per packet、DSI tx buffer 生命周期、
OPP 恢复投票、面板驱动、背光驱动在测试树里都已存在，和 7.3.8 一致，不是
这次差异的来源。

## 证据二：写入时机不对

测试树里的顺序（`dsi_7nm_phy_enable()`）：

```text
锁内：pll_enable_cnt = 1
      write CTRL_0 = DIGTOP_PWRDN_B | PLL_SHUTDOWNB
      write PLL_SYSTEM_MUXES = 0xc0      <-- 唯一一次
解锁
write CMN_PLL_CNTRL = 0                  <-- Assert PLL core reset
write CMN_RBUF_CTRL = 0
... LDO / rescode / lane 配置 ...
write CTRL_0 = 0x7f                      <-- Remove power down from all blocks
```

之后 `link_clk_set_rate()` 走 `dsi_pll_7nm_vco_set_rate()`，`link_clk_enable()`
走 `dsi_pll_7nm_vco_prepare()`；两者都会调用
`dsi_pll_enable_pll_bias()`，但此时计数已经是 1，全部提前返回，谁也不会
再写 mux。PLL 真正启动（`CMN_PLL_CNTRL = BIT(0)`）之前，mux 的写入点只
剩下那个位于 core reset 和全块上电之前的早期写。

7.3.8 的顺序相反：`phy_enable()` 完全不碰 mux，等 `vco_set_rate()` /
`vco_prepare()` 调用 bias helper 时才写。也就是说，写入发生在 PLL 复位
完成、所有块上电之后、PLL 启动之前 —— 这正是硬件手册要求
`PLL_SHUTDOWNB` 已置位才能访问 PLL 寄存器的窗口。

上游 `cb55f39bf7b1` 引入计数和 pre-seed 的理由是：`vco_set_rate()` /
`vco_recalc_rate()` 可能在 PLL 未 prepare 时被调用，读回 0。它没有考虑
bonded 双 DSI 里从 PHY 的写入路径也要经过同一个 helper。Qianhui v3 的
一行写补上了“至少写一次”，但保留 early-return 后，“写在哪一次”取决于
板子的调用顺序；liuqin 是 video mode + bonded + DSC，`phy_enable()` 先于
时钟 prepare，正好落在“写得太早”的路径上。

## 修复

测试树回到 7.3.8 的语义，但保留 7.4 的计数、锁和 `vco_*` 路径保护：

```c
static void dsi_pll_enable_pll_bias(struct dsi_pll_7nm *pll)
{
	unsigned long flags;
	u32 data;

	spin_lock_irqsave(&pll->pll_enable_lock, flags);
	pll->pll_enable_cnt++;
	WARN_ON(pll->pll_enable_cnt == INT_MAX);

	data = readl(pll->phy->base + REG_DSI_7nm_PHY_CMN_CTRL_0);
	data |= DSI_7nm_PHY_CMN_CTRL_0_PLL_SHUTDOWNB;
	writel(data, pll->phy->base + REG_DSI_7nm_PHY_CMN_CTRL_0);
	writel(0xc0, pll->phy->pll_base + REG_DSI_7nm_PHY_PLL_SYSTEM_MUXES);
	spin_unlock_irqrestore(&pll->pll_enable_lock, flags);
	ndelay(250);
}
```

同时删掉 `phy_enable()`/`phy_disable()` 里的 pre-seed、`pll_data` 和
Qianhui v3 的早期写。`dsi_pll_disable_pll_bias()` 不动：计数非零时仍然
提前返回，prepare 状态不会被一次 rate 读取拆掉。

为什么安全：

- 对已上电的 PLL 重写 `CNTRL_0`/`SYSTEM_MUXES` 是幂等的；
- disable 侧仍由计数保护，`vco_set_rate()`/`vco_recalc_rate()` 不会把
  已 prepare 的 PLL 断电；
- 对未 prepare 的 PLL，enable→disable 成对出现，最终状态和调用前一致；
- 不改变 divider/时钟拓扑，`44784327815b` 当初回退的原因（非 bonded 的
  clock divider 编程）不涉及。

## 上机验证

1. 启动后看 `dmesg | grep -i -E 'dsi|pll|dsi_phy|dpu'`，确认 `PLL(0)/(1)
   lock failed` 不出现；
2. `cat /sys/kernel/debug/dri/0/kms`，在 `dsi0_pll` / `dsi1_pll` 块里
   偏移 `0x28`（`SYSTEM_MUXES`，见
   `drivers/gpu/drm/msm/registers/display/dsi_phy_7nm.xml`）应为 `0xc0`；
   只有 `pll_on` 为真时 snapshot 才转储 PLL 块，所以要在亮屏状态下读；
3. 面板应直接出画面，背光正常；
4. 做 20 次 DPMS 关/开，确认每次都能亮；
5. 挂起/恢复一次，确认从 PHY 保存恢复后仍然显示。

## 上游计划

这个改法可以替代 Qianhui v3 作为更通用的修复（对 SM8750 也成立：早期写
即使生效，也只是多写一次）。发到 dri-devel 前需要：

- 说明为什么 enable 侧不能 early-return，而 disable 侧必须保留计数；
- 在非 bonded 平台（SM8250/SC7280 等）跑一遍，确认 clock divider 不受影响；
- 和 v3 的作者/Reviewer 对齐，避免两个补丁重复。

测试树先按上面的最小改动跑通，拆上游系列时再整理成独立 commit。

## 2026-12-13 实机定位：黑屏在第一次 modeset（~0.66 s），就是这条

实机反馈：黑屏发生在 dmesg `[0.661051]` 附近的 initcall，也就是 msm
第一次 modeset、从 bootloader 画面接管的那一刻，不是进桌面的时候。
这和 7.3 时代修掉的那次黑屏（`93c97bc8d85d`）是同一个症状。

由此可以确定：v3 的一行写**在这个 5nm PHY 上不生效**。原因是位置：

```text
dsi_7nm_phy_enable():
    写 CTRL_0(DIGTOP_PWRDN_B | PLL_SHUTDOWNB)
    写 PLL_SYSTEM_MUXES = 0xc0      <-- v3 的唯一一次，太早
    写 CMN_PLL_CNTRL = 0             <-- PLL core reset
    ...
    写 CTRL_0 = 0x7f                 <-- 全块上电
```

这次写落在 PLL core reset 之前、PLL 块上电之前，写不进去；之后所有
`vco_set_rate()`/`vco_prepare()` 的 bias 调用都因为计数已被 pre-seed 成 1
而提前返回，再也没有人写 mux。结果就是 mux 停在 0x0，PLL 输出没有接到
lane 上，第一次 modeset 就是黑屏。

`93c97bc8d85d`（以及 kernel-ark 的 `4a7fbdacffaa`）的做法是相反的：
`dsi_7nm_phy_enable()` 完全不碰 mux，等到 `vco_set_rate()`/`vco_prepare()`
里的 `dsi_pll_enable_pll_bias()` 才写——那时 core reset 已完成、块已上电、
PLL 还没启动，写进去才有效。

测试树里的 `0b053328d16b` 就是 `93c97bc8d85d` 本身（逐 hunk 对比一致，
只多了注释和 7.4 的 `devm_kzalloc_obj` 改名）。`390f6408877f` 里没有它，
所以仍然是 v3 的行为，黑屏依旧。

修好之后的序列（也就是 7.3.8 在这台机器上验证过的）：

```text
phy_enable(master/slave)        不碰 mux，计数保持 0
vco_set_rate()                  bias 0->1 写 mux=0xc0，结束后 1->0 清回 0
vco_prepare()                   bias 0->1 再写 mux=0xc0
                                CMN_PLL_CNTRL = BIT(0)，PLL 启动、锁定
```

第一次 modeset（~0.66 s 的 initcall）就落在这里，所以面板会保持点亮。
