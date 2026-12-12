# liuqin 上游化计划（2026-12-12）

目标：把 Xiaomi Pad 6 Pro（liuqin，SM8475）的设备支持按上游能接受的方式
拆成可 review 的 commit，最终进入 `torvalds/linux`；设备日常使用仍以
kernel-ark 7.3.8 的已验证内核为准。

## 0. 基线与边界

| 线 | 用途 |
|---|---|
| kernel-ark `liuqin-fedora`（fedora-7.3 / 7.3.8） | 设备在用、已验证的内核；日常和回退基线 |
| `linux/master`（v7.4-rc7 之后） | 上游补丁的唯一基线 |
| `linux/liuqin-sm8475`（本次新建） | 上游 SoC/板级 DTS 草稿，不安装到设备 |
| `xiaomipad-6pro-mainline` | 取 kernel-ark CI 产物组装镜像 |

规则：

- 设备内核改动走 kernel-ark；上游补丁走 `linux/`；两者不混。
- 上游每个 commit 必须能单独编译/审查，一个 commit 只做一件事。
- 不把 kernel-ark 的 7.3.8 提交直接 `format-patch` 发上游。
- 没有 in-tree user 的驱动补丁不发；DTS 是 SoC/板级支持的第一入口。
- 上游提交不夹带主线没有的设备名；本文件里的设备名只用于内部记录。

## 0.5 先全量 forward-port，再拆上游

这份计划不是“按外设一个一个试错”。先建一棵 `liuqin-7.4-test`，把
kernel-ark 7.3.8 上已经验证的 liuqin 适配（DTS、display/input/audio/USB/
storage/power 等驱动）整批 3-way 应用到 7.4，一次编译并装配 boot.img，
真机跑通后再从这棵测试树拆出上游 commit。

先查其他人正在做的实现，能复用/backport 就不要自己重写；协作图见
[`UPSTREAM-COLLAB.zh-CN.md`](UPSTREAM-COLLAB.zh-CN.md)。

测试树允许临时代码和下游驱动；上游树只取必要 hunk。权威清单是
kernel-ark 的 `rebase-notes.txt` / `liuqin-migration.md` 的 Series A–F；
`git diff --stat` 的 4114 个文件里绝大多数是 Fedora trim 的逐符号
`CONFIG_*`，真正设备代码只有 100 多个文件。清单和搬运方法见
[`7.4-FULL-PORT.zh-CN.md`](7.4-FULL-PORT.zh-CN.md)。

## 1. 已完成（本地提交，未发送）

分支：`linux/liuqin-sm8475`，基于 `master`（`b3b75d4f18`）。
生成的 patch/cover：`out/liuqin-sm8475/`。

| commit | 内容 |
|---|---|
| `3636289d9b3a` | `dt-bindings: arm: qcom: document the Xiaomi Pad 6 Pro` |
| `ca1d45f300ed` | `arm64: dts: qcom: add SM8475 SoC support` |
| `c5ec5d3b0ac7` | `arm64: dts: qcom: add the Xiaomi Pad 6 Pro (basic)` |

已做的检查：

- `dtc` 语法编译通过（含 `sm8450.dtsi`、PMIC dtsi、`sm8475.dtsi`）；
- 每个 patch `checkpatch --strict` 0 errors；只有“新增文件是否更新
  MAINTAINERS”的常规 warning；
- `git diff --check` 干净。

**没有做**：内核编译、`dtbs_check`、上机。这三个 commit 还不能发。

## 2. 提交拆分（后续阶段）

### Phase A：SoC + 基础板（当前）

1. `dt-bindings: arm: qcom: document the Xiaomi Pad 6 Pro`
2. `arm64: dts: qcom: add SM8475 SoC support`
3. `arm64: dts: qcom: add the Xiaomi Pad 6 Pro (basic)`

依赖：无新驱动；使用 SM8450 fallback。

验证：CI `make dtbs`、`make dtbs_check`；liuqin 用独立测试 boot，确认串口、
UFS root、USB。

风险：基础板没有显示/触摸，上游可能要求先有显示；如果 maintainer 不接受
“基础板”，把 A 作为 SoC 系列、板级等 Phase B 一起发。

### Phase B：显示与面板

1. `dt-bindings: display: panel: add the liuqin NT36532 compatibles`
   - `xiaomi,liuqin-tianma-nt36532` + `novatek,nt36532`
   - `xiaomi,liuqin-csot-nt36532` + `novatek,nt36532`
2. `drm/panel: nt36532: add the liuqin (Tianma) panel`
   - panel_info、init sequence、reset、DSC；不改 OnePlus 面板行为
3. `drm/panel: nt36532: add the liuqin (CSOT) panel`
   - 只在有 CSOT 整机时发；否则先只发 Tianma
4. `arm64: dts: qcom: liuqin: add the display and backlight`
   - mdss/dsi0/dsi1、panel、ktz8866；vddio/dvdd/vsp/vsn
5. `arm64: dts: qcom: liuqin: add the Tianma panel variant`
   - common dtsi + `-tianma.dts`
6. `arm64: dts: qcom: liuqin: add the CSOT panel variant`
   - `-csot.dts`；与 Tianma 共用板级 compatible

依赖：面板 binding/driver、背光 ktz8866 驱动/binding（如果 upstream 没有，
先发驱动或 omit 背光）。

验证：天马本机显示/亮度/息屏/冷启动；CSOT 需另一台。

### Phase C：触摸/键盘/背光

1. `Input: novatek: add the liuqin NT36523 touch firmware selection`
   - 变体 DTS 用 `firmware-name`，删除 cmdline/module 分支
2. `backlight: ktz8866: add the Kinetic KTZ8866 driver`
   - 如果没有 upstream 形状，先做 binding + driver
3. `HID: nanosic: add the WN8030 keyboard bridge`
   - 先确认上游 HID 接受方式
4. `arm64: dts: qcom: liuqin: add touch and keyboard`
   - 触摸 `panel = <&panel>`，键盘节点

依赖：驱动先有 upstream 形状；触摸固件进 linux-firmware（或留在下游）。

### Phase D：音频

1. `ASoC: cs35l41: ...` TDM slot 支持（如果 7.4 仍缺）
2. `ASoC: qcom: sc8280xp: liuqin sound card data`
3. `arm64: dts: qcom: liuqin: add audio`
4. topology/UCM 走 `linux-msm/audioreach-topology` / `alsa-ucm-conf`

依赖：DTS 的 sound card 有 user；校准文件不能公开再分发。

### Phase E：WLAN/PCIe/传感器/电源

- WLAN：PCIe node + ath11k；固件是否可进 linux-firmware 需单独谈。
- 传感器：ADSP/FastRPC，内核侧没有驱动；只上游用户态。
- 电池/充电：qcom_battmgr/charger 节点；按 upstream 驱动状态补。
- 键盘/霍尔/背光：按驱动 upstream 状态补。

### Phase F：后续/可选

- UFS 850：DTS OPP + `ufs-qcom` case；需要实测。
- pmic-glink 专用 compatible：v4 binding 合并后再用。
- eUSB2/bwmon 专用 compatible：先用 fallback，必要时再补。
- iris/video：当前主线有 iris 驱动但缺 SM8450 platform data；单独系列。
- CSOT 变体：需另一台机器验证。

## 3. 每个 commit 的模板

```text
subsystem: component: short imperative subject

Explain the hardware/problem, what the change does, and why it is safe
for existing users.  Mention fallbacks and what is deliberately left
out.  Do not mention an unsupported board unless it is the board being
added.

Signed-off-by: Yan Junzhe <yan_kernel@163.com>
```

- DTS commit 只改 DTS/Makefile；binding 与 DTS 分开；
- 驱动 commit 先 binding 后 driver；
- 一个变体一个 commit；
- 不把多个不相关的外设塞进一个 DTS commit；
- 新文件要检查 MAINTAINERS；
- 每个 commit 之后 `git format-patch`/`checkpatch`；系列发之前 `make dtbs`。

## 4. 验证门

1. **编译门**：`arm64 defconfig` + `make dtbs`；DTS 系列加 `make dtbs_check`；
2. **启动门**：liuqin 独立测试 boot（`linux/liuqin-dev` 或新测试分支），
   确认串口/UFS/USB/PCIe；
3. **外设门**：显示/触摸/音频/待机逐项；
4. **回退门**：保留 kernel-ark 7.3.8 的 boot.img 和模块，失败可回刷；
5. **上游门**：lore 查重、收件人、cover 证据等级。

## 5. 风险与待定

- `sm8475.dtsi` 的 provenance：文件头是 Danila Tikhonov 2024，BSD-3-Clause；
  提交前确认版权/署名，必要时重写而不是直接搬。
- 基础板没有显示，上游可能不接受；备选是把 Phase A 作为 SoC 系列，等
  Phase B 一起发。
- `qcom,sm8450` fallback 是兼容声明；如果 maintainer 要求显式 SM8475
  UBWC/PD/cpufreq 条目，再补三条小驱动补丁。
- PCIe gpio/polarity、mdss clock-names、UART20 CTS/RTS 需要真机确认，不能
  照搬 kernel-ark 的 `sm8450.dtsi` delta。
- 设备日常仍用 kernel-ark 7.3.8；上游系列在 C（7.4 测试内核）上验证，
  不要直接替换 A。

## 6. 临时 boot.img CI（`liuqin-7.4-test`）

为了在真机上验证 Phase A，另外建了一个**只用于测试**的分支：

- `linux/liuqin-7.4-test`，commit `8f041bd21173`；
- 基于 `liuqin-sm8475-test`，加上整个 A–F 设备 delta：
  - 完整 liuqin board DTS（mdss/双 DSI/面板/背光）；
  - kernel-ark 版本的 NT36532 面板驱动和 KTZ8866 背光驱动；
  - `.github/workflows/liuqin-kernel.yml`，复用集成仓的
    `tools/build-liuqin-fedora-boot.sh` 和 Fedora initramfs；
  - `liuqin/config/liuqin-test.config`，把 DRM/MSM/DSI/面板/背光都编进内核，
    避免测试 boot 依赖 rootfs 里的模块树。
- 这个分支**不是上游系列**，不用于发 patch；它的产物是 `boot.7z`，只用于
  验证屏幕、UFS、USB 能否在 7.4 树上启动。

触发方式（用户执行）：

```sh
cd /home/ubuntu/linux_kernel_git/linux
git push Github liuqin-sm8475-test
```

然后 GitHub Actions → `liuqin kernel` → Run workflow → 选
`liuqin-sm8475-test`；产物 `boot.7z` 里只有 `boot.img`（这个测试分支不构建 RPM）。

已知限制：

- 面板/背光驱动是从 kernel-ark 7.3.8 直接搬来的测试版本，不是 upstream 形状；
- 触摸/键盘/相机/传感器节点还在 DTS 里，但对应驱动没有进这棵 7.4 树；
- 只验证启动和显示，不验证完整设备功能；
- 失败时刷回 kernel-ark 7.3.8 的 boot.img。
