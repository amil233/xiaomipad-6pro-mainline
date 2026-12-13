# bonded dual-DSI 黑屏：PLL_SYSTEM_MUXES 的写入位置

## 2026-12-13 修正：先确认面板有没有被 probe

测试内核的实际 `.config` 里 `CONFIG_SM_DISPCC_8450=m`、
`CONFIG_DRM_SIMPLEDRM` 未开，而 `DRM_MSM`/DSI/面板是 built-in。built-in
的 `msm_drm` 在 ~0.66 s 的 initcall 上等不到 dispcc 时钟提供者，组件
master 不会 bind，面板驱动根本没有进入 `prepare`；同时没有 simpledrm，
earlycon 之后没有 fbdev console，所以交接时就是黑的。这解释了为什么
所有 DSI PHY 变体都没有可见变化：它们改在一条还没走到的路径上。

已在 `linux` 测试树修正为 `CONFIG_SM_DISPCC_8450=y`、
`CONFIG_DRM_SIMPLEDRM=y`，并在 workflow 里断言。bonded PLL 的设备
序列仍然要保留（`93c97bc8d85d` 的完整版本），但它是第二个条件，不是
这次黑屏的第一因。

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

### 7.3.8 的做法，以及为什么不能照抄

7.3.8 用 `93c97bc8d85d`（kernel-ark 的 `4a7fbdacffaa`）：去掉
`dsi_7nm_phy_enable()` 里的 `pll_enable_cnt = 1` pre-seed，删掉
`pll_data`，让 `dsi_pll_enable_pll_bias()` 每次调用都完整编程
`CNTRL_0` 和 `PLL_SYSTEM_MUXES`，计数只负责 disable 侧。这台机器验证过
它能点亮。

但这个提交本身被 `44784327815b` 回退了：它破坏了非 bonded 的 clock
divider 编程，别的平台会选错显示模式。所以它只能作为 kernel-ark 的设备
delta 或测试树临时状态，不能原样进 7.4 的上游系列。

### 7.4 原生修复（`dd6bdcbc6fff`）

两次尝试都失败了，这本身说明了根因不在“少写一次 mux”：

- v3（`ae0261861e56`）：在 `dsi_7nm_phy_enable()` 里补写 mux，实机仍黑；
- `09d24cd732b0`：改到 `vco_prepare()`、VCO 启动前写 mux，实机仍黑。

根因是 pre-seed 本身：`cb55f39bf7b1` 的 `pll_enable_cnt = 1` 假设“PHY
enable 就是给 PLL 上电的动作”，于是之后 `dsi_pll_enable_pll_bias()` 全部
提前返回。这个假设只对 standalone PHY 成立。bonded 双 DSI 共享一颗 PLL，
而 PLL 是在 PHY enable 之前就被 `vco_set_rate()` 配置的；pre-seed 让那时
的 bias helper 提前返回，PLL 的容量/偏置与 `PLL_SYSTEM_MUXES` 都没有按
序列编程：`CTRL_0` 的 `PLL_SHUTDOWNB` 与 `PLL_SYSTEM_MUXES` 没有在
`vco_set_rate()`/`vco_prepare()` 里被完整重写一遍。

修复（`dd6bdcbc6fff`）：pre-seed 只给 `MSM_DSI_PHY_STANDALONE`：

```c
if (phy->usecase == MSM_DSI_PHY_STANDALONE) {
	spin_lock_irqsave(&pll->pll_enable_lock, flags);
	pll->pll_enable_cnt = 1;
	spin_unlock_irqrestore(&pll->pll_enable_lock, flags);
}

/* de-assert digital and pll power down */
writel(DIGTOP_PWRDN_B | PLL_SHUTDOWNB, base + CTRL_0);
```

bonded 的 usecase 是 `MASTER`/`SLAVE`（`dsi_manager.c:99-101` 在 host
注册前就设好），所以它们不走 pre-seed，bias helper 会在
`vco_set_rate()`/`vco_prepare()` 里以计数 0 正常执行——这正是
`93c97bc8d85d` 给这台机器带来的可用序列；standalone 保持 7.4 原样，
`44784327815b` 回退所保护的非 bonded 路径一行都没动。

这不是“照抄 7.3.8”：standalone 的行为、计数、锁、pre-seed 语义都保留，
只有 bonded 的 PHY 换回完整 bias 序列。

### 回退

如果这一版仍不亮，本地分支 `dsi-revert-fallback`（`0b053328d16b`）是
`93c97bc8d85d` 的完整版本（连 standalone 也不 pre-seed），在这台机器上
验证过可用；把它推到 `liuqin-7.4-test` 即可回到已知可用的设备配置。

## 上机验证

1. 面板应在第一次 modeset（~0.66 s 的 initcall）之后保持点亮；
2. `cat /sys/kernel/debug/dri/0/kms`，在 `dsi0_pll` / `dsi1_pll` 块里
   偏移 `0x28`（`SYSTEM_MUXES`，见
   `drivers/gpu/drm/msm/registers/display/dsi_phy_7nm.xml`）应为 `0xc0`；
   只有 `pll_on` 为真时 snapshot 才转储 PLL 块，所以要在亮屏状态下读；
3. 20 次 DPMS 关/开，确认每次都能亮；
4. 挂起/恢复一次，确认从 PHY 保存恢复后仍然显示。

## 上游计划

这个改法可以直接发 dri-devel，替代/补充 Qianhui v3：

- 它不依赖“早期写会不会生效”，而是把写放死在 VCO 启动前的窗口；
- 保留 pre-seed 和计数，不碰 `44784327815b` 回退所保护的非 bonded 路径；
- 需要和 v3 的作者/Reviewer 对齐，并在非 bonded 平台跑一遍。
