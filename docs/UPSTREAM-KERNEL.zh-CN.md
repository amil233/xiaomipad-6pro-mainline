# 内核补丁上游审查

这份文件是我们发任何补丁之前的检查结果：每一条都回答四个问题——上游是不是
已经做了、主线的代码是不是还长这样、有没有在树内的使用者、会不会改到别的
平台。结论按“可发 / 需系列 / 需重做 / 不发”分组。

当前基线：设备内核 kernel-ark `liuqin-fedora`（Fedora 7.3.8 + 设备提交）；
上游树 `linux/` `master` = `b83b037f93`（7.4-rc6 之后）。补丁从 7.3.8 树导出，
“`git apply` 干净”只说明上下文没变，不说明它该不该发。

## 判定口径

| # | 检查 | 为什么 |
|---|---|---|
| A | 上游是否已有等价实现 | lore 搜标题；`git log -S`；读过代码 |
| B | 代码形状是否与主线一致 | 7.3.8 → 7.4 有重构，照搬会写出过时的实现 |
| C | 是否有树内使用者 | 没有使用者的修复会被问“谁需要它” |
| D | 跨平台影响 | 同一函数/回调的其他调用者会不会被改到 |
| E | binding / 文档依赖 | 新 compatible 必须先在 binding 里 |
| F | 依赖其他未上游补丁 | 决定它属于哪个系列 |
| G | 测试证据 | 真机或 CI；没有就写没有 |

## 不发：上游已有、已被取代或重复

| 补丁 | 依据 |
|---|---|
| `hci_qca` IBS 复位 | 已合入 bluetooth-next `580b036260fe` |
| `lpass` macro PM clock 顺序 | 被 `for-7.5` 的 runtime PM 系列取代，PM_CLK 已删除 |
| `of/platform` reserved-memory | 主线已把遍历限制在 `/reserved-memory` |
| `pmic_glink` 缺失 PDR | 主线已有 `pdr_available` 与“无 PDR 视为 UP” |
| `dwc3` 用户态 role switch | 主线已有 `allow_userspace_control = true` |
| `i2c: qcom-geni` 两个 SE 电源域 | 主线已有 `geni_se_domain_attach()`，i2c/serial/spi 都在用 |
| `a6xx` shutdown idle、`devfreq` idle | stable 修复 `575c09d24b6b`、`393dc23e4104` 已入 |
| `sc8280xp` per-DAI 板级数据 | 上游 `ea6e98472c65`，本地是 backport |
| `sc8280xp` AIF MI2S/TDM | 上游 `654d53e6901f`；本地的 revert 一并丢弃 |
| `audioreach` S24_LE 容器 | 上游 `feb416ba626e` |
| `serial: qcom-geni` suspend 屏蔽 IRQ | Praveen Talari 在途，几乎同实现 |
| `pinctrl SM8475` | Esteban Urrutia 的 v2 在途，未合并 |
| `drm/panel` 新驱动 / “只留这个驱动” / “fold” | 主线已有 `panel-novatek-nt36532.c`（OnePlus 面板）；应改为给它加 liuqin 面板描述 |
| `drm/msm/dsi` DSC slices | `dsc_slice_per_pkt` 已在主线（`dsi_host.c`）；只剩 tx buffer 生命周期一段需单独看 |

## 需系列：能修，但要有使用者才能发

| 补丁 | 缺什么 |
|---|---|
| `ufs: qcom` 850 MHz | 主线 `sm8450.dtsi` 的 unipro core clk 只到 300 MHz；850 只在我们的 `sm8475.dtsi` 里。**SM8475 的驱动支持主线已有**（clk/phy 都有 `qcom,sm8475`），缺的是 liuqin 板级 DTS。随板级 DTS 一起发 |
| `power: reset: msm-poweroff` 写 IMEM | 用了 `qcom,msm-imem-restart_reason`，但 `qcom,imem.yaml` 没有这个子节点，需先补 binding；也没有树内用户 |
| `power: reset: qcom-pon` warm PS_HOLD | 主线 `qcom-pon.c` 没有 reset type；需确认 PON 代际和 binding，随板级 |
| `arm64: dts: sm8475 PCIe0 PHY` | 没有 `sm8475.dtsi`；随板级 DTS |
| `pinctrl` / `pd_mapper` / `ubwc` / `cpufreq` 的 SM8475 条目 | 都是“让 SM8475/liuqin 能被识别”，随板级 DTS 一个系列 |
| `cs35l41` `set_tdm_slot` | 主线没有；in-tree CS35L41 都是立体声 I2S，TDM 用法只在 liuqin。先和正在改该文件的 Dawid Wróbel 沟通，再随音频系列 |
| `sc8280xp` liuqin TDM 板级数据 / “TDM 参数交给流” | 上游已有 per-DAI 框架（`ea6e98472c65`），我们的板级数据要按这个形状重写，随 DTS |
| `audioreach` legacy TDM sink / TDM 配置解析 / q_factor | 固件特定（`0x0700100e`），上游只有 Audio-IF。很可能被建议升级固件，随音频系列做 RFC |
| `ktz8866` 双芯片 | 主线是单芯片驱动；我们的做法是文件作用域指针加镜像写，先重构成实例安全再谈上游 |
| `drm/msm/dsi` bonded PLL | 上游明确 revert 过（`4478432781`），要发必须证明非 bonded 平台不回归 |
| `drm/msm/dpu` 四 mixer | 主线只有 `CRTC_DUAL_MIXERS`；这块可能是通用能力，但 review 面大，需先读代码确认没有别的做法 |
| `qcom_battmgr` liuqin 电池/充电 | 绑定机型字符串和厂商路径；要等 DTS 和通用 compatible |
| `camss` / `camcc` SM8475 | 相机是 backlog；`camss-csid-680.c` 主线已有，VFE/时钟需按主线形状做 |
| `tee: QSEECOM` 三件套 | 新框架（约 1000 行），ABI 和安全模型要先和 TEE 维护者谈 |
| `input: NT36523` 触摸驱动 | 新驱动；注意主线已有同名的**面板**驱动，提交前必须改名 |
| `HID: Nanosic`、`phy: I2C eUSB2 repeater` | 新驱动，需 binding + DTS 使用者 |
| `misc: FPC1264` | OEM 用户态 ABI，不打算上游 |

## 可发：自包含、有树内路径、无 binding 依赖

按“改动小、风险低”排序：

| # | 补丁 | 上游现状（已查） | 影响面 |
|---|---|---|---|
| 1 | `ASoC: wcd938x` 无 regmap 时处理 RX IRQ | 主线 `wcd-common.c` 仍直接 `regmap_read()`，bug 在 | 回调有两个调用者（wcd9380、pm4125）；返回值在 `soundwire/bus.c` 被忽略，改返回值无副作用 |
| 2 | `usb: typec: ucsi: glink` 注册失败保持未注册 | 主线 `ucsi_glink.c` 的 register work 未在失败时回退状态 | 只影响 glink 后端 |
| 3 | `usb: typec: ucsi` 清 stale CCI ack | 主线 `ucsi_reset_ppm()` 只清 RESET_COMPLETE，不处理滞留的 ACK_COMPLETE | 影响所有 UCSI 平台，需要小心，先做复现说明 |
| 4 | `net: rtnetlink` 未命名 parent | 主线仍 `strlen(dev_name())`，无名设备会空指针 | 走 netdev，改动一处 |
| 5 | `ASoC: qcom: q6apm` capture 从 trigger 启动 | 主线 `q6apm_dai_prepare()` 仍 `graph_start` | 影响所有用 q6apm 的平台，要先解释不回归 |
| 6 | `drm/msm` 暴露 `gpu_busy_percent` | 主线没有该 sysfs 属性 | 新增 ABI，先问 DRM 维护者 |
| 7 | `drm/msm/dpu` resume 恢复 core clock OPP 投票 | 主线 resume 路径没有恢复投票 | 只影响 DPU 平台 |
| 8 | `drm/msm` 大 submit 回退 vmalloc | 主线 `msm_gem_submit.c` 没有该回退，但代码已改，需重读 | 需确认当前分配方式后再决定 |

## 别人在做，我们只做验证

| 在途 | 谁 | 我们的动作 |
|---|---|---|
| `serial: qcom-geni` 清挂起 IRQ | Praveen Talari | 上机验证，给 Tested-by；不另发 |
| `pinctrl SM8475` v2 | Esteban Urrutia | 在他的线程 review/催，不另发 |
| `pmic-glink` SM8475 compatible | Esteban Urrutia | 同上 |
| Iris secure PAS/IOMMU v12 | Vishnu Reddy | 我们的 secure ARP 要建在这上面 |

## 结论与下一步

1. **先发 #1–#5 里最小的一个**：`wcd938x` RX IRQ。它 bug 明确、无 binding、
   无使用者问题，返回值改动不影响调用者。
2. 每条发的补丁都要在 commit message 里写清“为什么主线需要它”，并注明
   真机或编译验证的来源。
3. 板级的东西（DTS、SM8475 识别、UFS 850、音频板级）做成一个 liuqin 板级
   系列，等前面几条建立 review 关系后再发。
4. 相机、QSEECOM、新驱动放最后。
