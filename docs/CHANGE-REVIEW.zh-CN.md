# liuqin 7.4 测试树逐文件改动审查

审查对象：`linux/liuqin-7.4-test`，相对 7.4 上游 `b3b75d4f18`，共 89 个文件。

审查标准：

- **必要性**：这个改动对应 `liuqin-migration.md` 的哪个 Series/commit；
- **上游关系**：7.4 是否已有等价实现，能否直接复用/backport；
- **影响范围**：只影响 liuqin，还是共享驱动/核心代码；
- **可验证性**：DTS/绑定可静态检查，驱动需要编译/上机；
- **是否应进上游**：测试树例外必须标出，不能原样提交。

## 0. 结论

- 没有发现“无理由”的改动；每个文件都能对应 A–F 的某个设备需求或测试配置。
- 发现并修复了 1 个真实适配问题：root compatible 缺 `qcom,sm8450` fallback。
- 发现并回退了 3 个不应保留的改动：
  - `wcd-common.c` 里被撤回的 v1 early-return；
  - `dsi_phy` 里删掉 7.4 PLL refcount/pll_data 的设备版本；
  - `of/platform.c` 只有注释、无行为变化的 no-op。
- 保留 2 个**测试树例外**：`sc8280xp.c`、`panel-novatek-nt36532.c`；拆上游时必须重做。
- 共享驱动已尽量合并到 7.4；Kconfig/Makefile 没有删除 7.4 条目。

## 1. 逐文件表

# 逐文件改动审查（liuqin-7.4-test，最终版）

审查对象：`git diff b3b75d4f18..HEAD`，共 88 个文件。

方法：对照 `liuqin-migration.md` Series A–F、7.4 上游和 kernel-ark 7.3.8 delta；共享文件三方合并，新增文件检查来源/配置/绑定。

| 文件 | 变更 | 理由 | 影响 | 状态 |
|---|---|---|---|---|
| `.github/workflows/liuqin-kernel.yml` | +276/-0 | 测试用 boot.img CI：复用集成仓装配脚本；不上游 | 仅测试分支 | TEST-ONLY |
| `Documentation/devicetree/bindings/arm/qcom.yaml` | +6/-0 | liuqin board binding，SM8450 fallback | 只影响 liuqin 新板 | UPSTREAM-DRAFT |
| `Documentation/devicetree/bindings/phy/nxp,ptn3222.yaml` | +38/-1 | eUSB2 repeater binding | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `arch/arm64/boot/dts/qcom/Makefile` | +1/-0 | 构建 liuqin DTB | 只影响 liuqin 新板 | UPSTREAM-DRAFT |
| `arch/arm64/boot/dts/qcom/sm8475-xiaomi-liuqin.dts` | +2158/-0 | liuqin 完整板级数据 | 只影响 liuqin 新板 | UPSTREAM-DRAFT |
| `arch/arm64/boot/dts/qcom/sm8475.dtsi` | +123/-0 | SM8475 SoC override | 只影响 liuqin 新板 | UPSTREAM-DRAFT |
| `drivers/firmware/cirrus/cs_dsp.c` | +2/-0 | CS35L41 校准依赖的 DSP 控制接口 | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/firmware/qcom/qcom_scm.c` | +444/-3 | QSEECOM 应用加载/listener（D1） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/adreno/a6xx_gmu.c` | +75/-1 | GPU 故障恢复/rail/CX/HFI（B1-B3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/adreno/a6xx_gmu.h` | +2/-0 | GPU 故障恢复/rail/CX/HFI（B1-B3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/adreno/a6xx_hfi.c` | +8/-4 | GPU 故障恢复/rail/CX/HFI（B1-B3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c` | +10/-1 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.h` | +3/-3 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder.c` | +3/-3 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_encoder_phys.h` | +1/-1 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_hw_catalog.h` | +1/-1 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_hw_mdss.h` | +1/-1 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_kms.c` | +56/-0 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/disp/dpu1/dpu_plane.c` | +11/-2 | DPU 四 mixer/双 DSI/OPP（B6/B8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c` | +15/-4 | bonded DSI：pre-seed 只给 standalone PHY，bonded 让 bias helper 正常跑 | standalone 保持 7.4，非 bonded 不变 | UPSTREAM-PENDING |
| `drivers/gpu/drm/msm/dsi/dsi_host.c` | +49/-18 | DSI DSC slice/双 DSI tx buffer（B9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/msm_gem_submit.c` | +13/-4 | 大 submit vmalloc 回退（B5） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/msm_gpu.c` | +39/-0 | GPU busy/devfreq（B4） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/msm_gpu.h` | +11/-0 | GPU busy/devfreq（B4） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/msm/msm_gpu_devfreq.c` | +11/-0 | GPU busy/devfreq（B4） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/gpu/drm/panel/panel-novatek-nt36532.c` | +639/-29 | liuqin 天马/CSOT 面板（B13）；测试树例外 | 测试树例外；上游必须重做 | TEST-EXCEPTION |
| `drivers/hid/Kconfig` | +17/-0 | Nanosic WN8030 键盘（C2） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/hid/Makefile` | +1/-0 | Nanosic WN8030 键盘（C2） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/hid/hid-nanosic.c` | +1282/-0 | Nanosic WN8030 键盘（C2） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/i2c/busses/i2c-qcom-geni.c` | +11/-0 | i2c SE 双 power domain（A7） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/input/touchscreen/Kconfig` | +3/-0 | NT36523 触摸（C1） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/input/touchscreen/Makefile` | +1/-0 | NT36523 触摸（C1） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/input/touchscreen/nt36523/Kconfig` | +11/-0 | NT36523 触摸（C1） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/input/touchscreen/nt36523/Makefile` | +7/-0 | NT36523 触摸（C1） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/input/touchscreen/nt36523/nt36xxx.c` | +2210/-0 | NT36523 触摸（C1） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/input/touchscreen/nt36523/nt36xxx.h` | +284/-0 | NT36523 触摸（C1） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/input/touchscreen/nt36523/nt36xxx_fw_update.c` | +923/-0 | NT36523 触摸（C1） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/input/touchscreen/nt36523/nt36xxx_mem_map.h` | +670/-0 | NT36523 触摸（C1） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/misc/Kconfig` | +12/-0 | FPC1264 指纹控制（C3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/misc/Makefile` | +1/-0 | FPC1264 指纹控制（C3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/misc/fpc1264_spi_diag.c` | +646/-0 | FPC1264 指纹控制（C3） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/phy/qualcomm/Kconfig` | +8/-0 | I2C eUSB2 repeater（A20） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/phy/qualcomm/Makefile` | +1/-0 | I2C eUSB2 repeater（A20） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/phy/qualcomm/phy-qcom-i2c-eusb2-repeater.c` | +444/-0 | I2C eUSB2 repeater（A20） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/power/reset/msm-poweroff.c` | +42/-0 | PON/PS_HOLD 重启（A21/A22） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/power/reset/qcom-pon.c` | +93/-0 | PON/PS_HOLD 重启（A21/A22） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/power/supply/qcom_battmgr.c` | +978/-4 | liuqin 电池/充电（A23） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/remoteproc/qcom_q6v5_pas.c` | +6/-0 | SLPI auto_boot（A10） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/rpmsg/qcom_glink_native.c` | +65/-13 | endpoint 前的 glink 消息（A9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/soc/qcom/mdt_loader.c` | +288/-0 | split image 拼接（D2） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/soc/qcom/pmic_glink.c` | +38/-1 | PDR 状态缺失/USBC trace（A11/A12） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/tee/Kconfig` | +1/-0 | QSEECOM TEE（D3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/tee/Makefile` | +1/-0 | QSEECOM TEE（D3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/tee/qseecom/Kconfig` | +28/-0 | QSEECOM TEE（D3） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/tee/qseecom/Makefile` | +3/-0 | QSEECOM TEE（D3） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/tee/qseecom/core.c` | +1911/-0 | QSEECOM TEE（D3） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/tty/serial/Kconfig` | +24/-0 | earlycon-simplefb/geni serial（A5/A6） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/tty/serial/Makefile` | +1/-0 | earlycon-simplefb/geni serial（A5/A6） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/tty/serial/earlycon-simplefb.c` | +355/-0 | earlycon-simplefb/geni serial（A5/A6） | 新驱动；仅 liuqin 配置启用 | NEW |
| `drivers/tty/serial/qcom_geni_serial.c` | +22/-3 | earlycon-simplefb/geni serial（A5/A6） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/ufs/host/ufs-qcom.c` | +3/-0 | 850 MHz case（A8）；DTS 未启用 | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/ufs/host/ufs-qcom.h` | +1/-0 | 850 MHz case（A8）；DTS 未启用 | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/usb/dwc3/drd.c` | +1/-0 | dwc3 role switch（A15） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/usb/typec/ucsi/ucsi.c` | +38/-6 | UCSI PPM reset/注册（A13/A14）；Vladyslav v3 后续 | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `drivers/usb/typec/ucsi/ucsi_glink.c` | +11/-1 | UCSI PPM reset/注册（A13/A14）；Vladyslav v3 后续 | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `include/drm/drm_mipi_dsi.h` | +2/-0 | DSC slices per packet helper（B9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `include/linux/firmware/qcom/qcom_scm.h` | +77/-0 | QSEECOM 应用加载/listener（D1） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `include/linux/soc/qcom/mdt_loader.h` | +16/-0 | split image 拼接（D2） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `include/linux/tee_core.h` | +18/-0 | QSEECOM TEE（D3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `include/uapi/linux/tee.h` | +1/-0 | QSEECOM TEE（D3） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `liuqin/config/liuqin-test.config` | +31/-0 | 测试分支配置 | 仅测试分支 | TEST-ONLY |
| `liuqin/config/liuqin.config` | +54/-0 | 测试分支配置 | 仅测试分支 | TEST-ONLY |
| `sound/soc/codecs/cs35l41.c` | +218/-3 | CS35L41 TDM/校准（E11/E12） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/cs35l41.h` | +2/-0 | CS35L41 TDM/校准（E11/E12） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/lpass-macro-common.c` | +33/-0 | LPASS macro PM clock 顺序（E10） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/lpass-macro-common.h` | +1/-0 | LPASS macro PM clock 顺序（E10） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/lpass-rx-macro.c` | +1/-5 | LPASS macro PM clock 顺序（E10） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/lpass-tx-macro.c` | +1/-5 | LPASS macro PM clock 顺序（E10） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/lpass-va-macro.c` | +1/-5 | LPASS macro PM clock 顺序（E10） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/wm_adsp.c` | +15/-2 | 校准 wm_adsp（E12） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/codecs/wm_adsp.h` | +2/-0 | 校准 wm_adsp（E12） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/common.c` | +2/-1 | TDM 公共 helper（E8） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/qdsp6/audioreach.c` | +163/-5 | legacy TDM sink（E9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/qdsp6/audioreach.h` | +33/-0 | legacy TDM sink（E9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/qdsp6/q6apm-dai.c` | +27/-10 | q6apm/legacy TDM（E6/E7/E9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/qdsp6/q6apm-lpass-dais.c` | +12/-0 | LPASS macro PM clock 顺序（E10） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/qdsp6/q6apm.c` | +42/-8 | q6apm/legacy TDM（E6/E7/E9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/qdsp6/topology.c` | +13/-0 | q6apm/legacy TDM（E6/E7/E9） | 共享驱动；已合并 7.4，其他板不在此配置启动 | MERGED |
| `sound/soc/qcom/sc8280xp.c` | +127/-123 | liuqin TDM 机器数据（E8）；测试树例外 | 测试树例外；上游必须重做 | TEST-EXCEPTION |


## 2. 发现的具体问题

### 2.1 root compatible 缺 SM8450 fallback（已修）

```dts
- compatible = "xiaomi,liuqin", "qcom,sm8475";
+ compatible = "xiaomi,liuqin", "qcom,sm8475", "qcom,sm8450";
```

UBWC、PD mapper、cpufreq-dt blocklist 只匹配 `qcom,sm8450`；缺 fallback 会让这些共享驱动不生效。commit `563dc21f4bd2`。

### 2.2 wcd-common 的 v1 early-return（已回退）

全量导入时带进了：

```c
if (!regmap)
    return 0;
```

这正是之前 Sashiko 指出、已经撤回的 wcd v1：跳过 RX 状态复查，返回值也不对。已回到 7.4 实现。以后如果恢复修复，应使用正确的 codec regmap/复查循环，而不是 early return。

### 2.3 bonded dual-DSI：每次 bias 使能都要写 PLL_SYSTEM_MUXES

7.3 上 liuqin 必须启用 bonded DSI，否则屏幕不亮。`44784327815b` 在 v7.3-rc1
回退了 `93c97bc8d85d`，因为旧修复破坏了非 bonded 的 clock divider；
v7.3.8 和 v7.4 都继承了这个回退。回退后 `PLL_SYSTEM_MUXES` 在首次 PHY
enable 时不会被写成 0xc0，bonded 面板会黑屏。

7.3.8 设备树靠 kernel-ark `4a7fbdacffaa` 恢复：让
`dsi_pll_enable_pll_bias()` 每次调用都写 mux，计数只 gate disable。

测试树先按 Xu Qianhui v3（`ae0261861e56`）加了一行早期写，实机仍然黑屏。
原因是位置：那一行在 `dsi_7nm_phy_enable()` 的 PLL core reset 和
`CTRL_0 = 0x7f` 全块上电之前，之后的 `vco_set_rate()`/`vco_prepare()` 都
因计数非零提前返回，没有任何一次写在“复位完成、块已上电、PLL 启动前”
这个窗口。

7.3.8 用 `93c97bc8d85d`（kernel-ark `4a7fbdacffaa`）恢复，实机可用，但
它因为破坏非 bonded 的 clock divider 被 `44784327815b` 回退，不能原样
作为 7.4 的最终修复。

两次局部补写都失败（v3 在 `phy_enable()`、`09d24cd732b0` 在
`vco_prepare()`），根因是 pre-seed 本身：bonded 的共享 PLL 在 PHY
enable 之前就被 `vco_set_rate()` 配置，pre-seed 让 bias helper 提前返回。

现在用 `dd6bdcbc6fff`：pre-seed 只对 `MSM_DSI_PHY_STANDALONE` 生效，
bonded 的 `MASTER`/`SLAVE` 不 pre-seed，bias helper 正常执行，即
`93c97bc8d85d` 给这台机器的序列；standalone 保持 7.4，非 bonded 的
divider 路径不变。回退分支 `dsi-revert-fallback` 是完整
`93c97bc8d85d`，验证过可用。
分析见 [`DISPLAY-BONDED-PLL.zh-CN.md`](DISPLAY-BONDED-PLL.zh-CN.md)。

**Junjie Cao 的 NT36532 v3 不能解决这个问题**：它负责面板数据、双 DSI
attach 和 DSC，不会编程 PHY 的 `PLL_SYSTEM_MUXES`。主线面板驱动和 PHY
修复是两件事。

### 2.4 of/platform 是 no-op（已删）

设备 delta 只加了一段注释，7.4 已经按 `/reserved-memory` 子节点遍历；没有行为变化，已从测试树移除。

### 2.5 KTZ8866 用上游单芯片驱动（已处理）

liuqin 只有一颗 KTZ8866；不引入 fork 的双芯片全局指针/EPROBE_DEFER。backlight 文件已回到 7.4。

### 2.6 测试树例外（已登记，拆上游前必须重做）

#### 2.6.1 `sound/soc/qcom/sc8280xp.c`（E8/E9）

- 设备版本相对 7.4 删掉约 123 行，包括 `snd_init` 字段、`nord_snd_init()` 等
  7.4 machine-driver 代码；
- 测试树只跑 liuqin，暂时可用，但**不能原样进上游**；
- 重做方法：从 7.4 的 `sc8280xp.c` 出发，只加 liuqin 需要的：
  - TDM backend 的 hw_params fixup 跳过；
  - 每个 codec 的 TDM slot；
  - codec component sysclk 兼容；
  - `sm8450_priv_data` 的 liuqin TDM DAI data；
  - **保留** 7.4 的 `snd_init`/`nord_snd_init`。
- E9 的 legacy TDM sink（`0x0700100e`）单独放在 `audioreach`/`topology`，
  不和 E8 混在一个 commit。

**上游/邮件列表检查（2026-12-12）**：

- lore 搜 `"0x0700100e"` / `"legacy TDM"`：无结果；
- 搜 `sc8280xp TDM CS35L41`：没有 liuqin 机器驱动，只有通用 ASoC/CS35L41 工作；
- Dawid Wróbel 的 CS35L41 PLL v2 是 PLL 编程，不是 TDM 机器数据，不能替代 E8；
- 结论：E8/E9 目前没有别人在做，按 7.4 结构自己写，继续关注 ASoC list。

#### 2.6.2 `drivers/gpu/drm/panel/panel-novatek-nt36532.c`（B13）

- 设备版本带 liuqin 天马/CSOT 数据，但相对 7.4 删掉了部分 CSOT/上游代码；
- 重做方法：**以 7.4 主线 NT36532 驱动为 base**，只加：
  - liuqin Tianma/CSOT 的 `panel_info`、mode、DSC、init sequence、reset、supplies；
  - `xiaomi,pipa-nt36532`（或最终确定的变体）compatible；
  - 双 DSI/DSC slice 数据；
  - 删除 `panel_module` 这类下游选择方式，改用 compatible/变体 DTS。
- 主线已经有 dual-DSI 和 `csot_panel_info`；不要新写一个面板驱动。

**上游/邮件列表检查（2026-12-12）**：

- 主线已有 Junjie Cao 的 NT36532 驱动（v3，已合并）；
- lore 搜 `nt36532 liuqin`：无结果；
- 没有 liuqin 面板 series；以 Junjie 的主线驱动为 base，不另起驱动。

## 3. 影响范围

- **DTS/binding**：只影响 liuqin 新板；不改公共 `sm8450.dtsi`。
- **新驱动**（nt36523、nanosic、qseecom、fpc1264、eUSB2 repeater、earlycon-simplefb）：只被 liuqin 配置启用，编译/上机前不影响其他板。
- **共享驱动**（MSM/DPU/DSI/audio/USB/PMIC/tee 等）：设备 delta 已合并到 7.4；其他板不在这套配置里启动，但拆上游时仍要逐条 review。
- **Kconfig/Makefile**：只增加条目，没有删除 7.4 条目。

## 4. 验证状态

已做：

- board DTS + `sm8475.dtsi` + PMIC dtsi 用 `dtc` 编译通过；
- 新旧驱动 API/头文件抽查（drm_panel、DSI、TEE、ASoC、HID、earlycon）；
- 检查 board 的 compatible 是否有驱动/绑定匹配；
- 三方合并/上游删除检查。

未做：

- 内核编译；
- `dtbs_check`；
- 真机启动/显示/触摸/音频/USB。

## 5. 下一步

1. push `liuqin-7.4-test` 跑 CI；
2. 按编译错误修 7.4 API/Kconfig；
3. 上机先确认屏幕，再确认 UFS/USB；
4. 面板点亮后做 DPMS 循环和挂起/恢复，确认 mux 每次都被重写；
5. 上游拆分时重做 sc8280xp/panel 两个例外。
