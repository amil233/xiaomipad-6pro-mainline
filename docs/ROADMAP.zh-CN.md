# 工作优先级（2026-12-09）

这份文件回答“现在先做什么、后做什么、为什么”。它不记录每天的改动；
当前设备状态看 [`STATUS.zh-CN.md`](STATUS.zh-CN.md)。

## 0. 结论

1. **先保住可用的东西，再动设备。** 冻结当前内核/镜像，备份旧 Git 仓库和分支，
   再开始迁移。
2. **先搭工作流，不急着发补丁。** `b4` 和主线 `linux/` 的工作流是后续所有上游
   工作的地基；它不影响设备，可以在迁移之前完成。
3. **四个迁移按风险从低到高做：音频调音 → 待机 → 视频硬编/硬解 → 相机。**
   音频和待机主要动用户态/DTB，见效快；视频和相机动内核，必须单独验证、可回滚。
4. **上游化与迁移并行，但不要混在一起。** 通用内核修复可以现在就用 `b4` 发；
   相机、视频、待机的板级补丁大多依赖 liuqin DTS，不适合立即上游。
5. **旧 GitHub fork 先备份，再决定是否删除。** 它不是空仓库：有 15 个分支、
   约 6 GB 历史。删除能腾出 fork 名额，但不是上游化的前提。

## 1. 当前基线

| 项 | 状态 |
|---|---|
| 内核 | kernel-ark `liuqin-fedora`，7.3.8 + 设备提交，已在实机启动 |
| 根 | Fedora 45 KDE Plasma Mobile，`userdata` ext4，A 槽启动 |
| 可用 | 启动、显示、触控、音频、传感器、Wi-Fi、`dnf`、首次设置 |
| 参考 | `liuqin-fedora/`（psych2090707 的 Fedora Remix，内核 7.3.7） |
| 主线 | `linux/` v7.4-rc6，用于 `b4` 和上游补丁 |
| 工具 | `b4` 0.16.0 在 `~/.local/bin/b4`；`gh` 已登录 |

## 2. 优先级总表

| 优先级 | 工作 | 主要收益 | 依赖 | 风险 | 建议 |
|---|---|---|---|---|---|
| P0 | 冻结、备份、目标文档统一 | 防止误删/回滚失败；消除目标冲突 | 无 | 低 | 先做 |
| P0 | `b4`/git 工作流 | 上游化可持续 | `linux/`、邮件或 web 端点 | 低 | 先做，见 `KERNEL-WORKFLOW.zh-CN.md` |
| P0 | 旧 fork 备份与决策 | 释放 fork 名额；保留历史 | 备份空间 | 中 | 先备份，后决定 |
| P1 | 音频调音 | 日常体验最直接 | 设备、原厂调音文件 | 中（扬声器保护） | 先做 stereo，quad 后置 |
| P1 | 待机 | 电池与发热收益大 | DTB 装配、真机电流测试 | 高（睡死/唤醒失败） | 只先做已验证的 DTB 修正 |
| P2 | 视频硬编/硬解 | 播放/录制体验 | 7.3.8 rebase、Iris 固件 | 高（secure memory/SMMU） | 单独分支、可回滚 |
| P3 | 相机全栈 | 前后摄可用 | DTS、libcamera、固件、应用 | 很高 | 最后做，前后摄分开 |
| P2（并行） | 通用内核上游 | 长期维护成本下降 | `b4`、干净主线分支 | 中 | 与迁移并行，先发通用修复 |

## 3. 四个迁移

### 3.1 音频调音（P1）

**迁移什么**

- 原厂四声道 Music 调音：Digital PCM 817（0 dB）、Analog 18、DRE、HW Noise Gate
  的 idle/active 值。
- `HiFi.conf` 里“校准已加载才放开音量”的 gate，以及 `liuqin_speaker` 的
  `LibraryConfig` hook。
- 可选：`HiFi-Quad.conf` 和 `50-quad-upmix.conf`（真 4.0 + 立体声上混）。

**不迁移什么**

- psych 的 GNOME 音频定制、`snapshot`/`showtime` 包装、KDE 默认值。
- 未标定就放开硬件音量的写法；安全 gate 必须保留。

**依赖与风险**

- 原厂调音文件不能公开再分发，只能由用户从自己的 ROM 提取；集成仓只放
  staging 工具和校验和。
- `HiFi-Quad` 依赖 `ASPRX1/2 Slot Position` 这类内核控件；我们当前内核只有
  `set_tdm_slot`，没有这些控件。先做 stereo，quad 等内核补丁。
- 音频改动直接影响扬声器保护，必须先小音量、短时间试，保留 mute/fallback。

**验收**

- `speaker-test` 四声道、音乐、视频、低音量都正常；
- `Speaker Calibration Loaded` 为 1，`amixer` 读回 817/18/DRE/NG 符合预期；
- 无破音、无保护 DSP 反复限幅、无过热。

### 3.2 待机（P1）

**迁移什么**

- `tools/liuqin-standby-dt.py` 的 5 项 DTB 修正：ABL overlay sink 的
  `#clock-cells`、crypto/PMU 关闭、CAMCC 去掉 `interconnects`、四路面板
  regulator 去掉 `always-on`。
- `tools/suspend-log` 的通用采集器（`pre/post`、事件快照、报告）；GNOME 通知
  记录部分不迁移或改成 KDE 对应物。

**不急着迁移什么**

- `kernel/device-extras/ipcc-suspend`、`early-wake`、`audio-pm`：psych 自己标注
  “候选/未验收”，有过夜失败记录。先做 DTB 和日志，再单独评估这些内核补丁。

**依赖与风险**

- DTB 修正要在 boot 装配阶段应用，必须保留原 DTB 作为回退。
- 待机失败可能睡死；需要串口/救援和可快速回滚的 boot。
- 目标电流参考 psych 的 7.3.5 实测 26.7–32.8 mA；我们的 7.3.8 需要复测。

**验收**

- 20 分钟、4 小时、整夜待机；记录电流、唤醒原因、是否有 early wake；
- 屏幕、触控、Wi-Fi、音频、充电在唤醒后恢复；
- 失败能通过旧 boot.img 回滚。

### 3.3 视频硬编/硬解（P2）

**迁移什么**

- Iris2 secure ARP H.264/H.265 编码、H.264 level 下限；
- DRC `HFI_BUF_FW_FLAG_LAST` 修复（修复 seek(0) 死锁）；
- 可选：有界 GMU dump 重试（`0008`）。
- 内核补丁来自 psych `kernel/experiments/linux-7.3.7/media-stack/patches/`，
  以 7.3.7 为基线，需要重放到 7.3.8/Fedora。

**不迁移什么**

- GNOME Showtime 的 `GDK_DISABLE` 包装；KDE 用 GStreamer/FFmpeg/mpv 验证即可。

**依赖与风险**

- secure memory/SMMU 改动 26 个文件，涉及 `arm-smmu-qcom` 和 Iris 固件；
  失败可能导致 GPU/视频不恢复。
- 需要确认 Fedora 的 `linux-firmware` 有匹配的 Iris 固件。
- 单独分支、单独 boot，先验解码再验编码。

**验收**

- H.264/H.265 硬解、seek(0)、分辨率切换、长时间播放；
- 硬编输出可被播放器解码；
- GPU/视频挂起恢复、无 SMMU fault。

### 3.4 相机全栈（P3）

**迁移什么**

- 前摄 IMX596、后摄 S5KJN1 + GT9764 对焦、IFE680 硬件 ISP、PM8350C 闪光、
  CCI0 上电；
- camcc SM8475 GDSC/RCG、camss SM8475 VFE/CSID 时钟和停流；
- DTS 相机节点、libcamera 配置、前后摄 EEPROM 校准服务。

**注意**

- 相机目前在工作区 `AGENTS.md` 里是**非目标**。要迁移，先把目标改成
  “相机可用”，并更新非目标列表；否则文档和目标自相矛盾。
- psych 的相机用户态是 GNOME/libcamera 组合；KDE 侧要选应用（例如
  `kamoso`/PipeWire 摄像头），不要照搬 `liuqin-camera` 包装。
- 这是四个里最大的一块：内核约 2790 行 + DTS + libcamera + 校准，必须
  前后摄分开、每步上机。

**验收**

- 后摄拍照/录像、前摄拍照、对焦、闪光、旋转方向；
- 相机不阻塞启动和待机；失败不影响其他功能。

## 4. 工作区整理（P0，随迁移推进）

目标：**一个状态页、一个路线图、一套构建/安装/救援文档；参考仓库和归档分开。**

具体动作：

1. 更新 `AGENTS.md`：目标加入“四个改进”和“上游化”，相机从非目标移出；
   非目标保留电源键、指纹、SELinux 收紧。
2. 更新 `README.md`：目录表加入 `linux/`（主线工作区）和 `liuqin-fedora/`
   （参考仓库），说明哪些是当前、哪些是参考、哪些是归档；删掉过期的体积数字。
3. `docs/` 只保留：状态、路线图、构建、安装、救援、上游（内核/用户态）。
   日期日志、一次性分析移入 `docs/archive/`，不再维护。
4. 统一术语：第一次出现时解释 DRE、NG、ARP、IFE、DTB、UCM；不要用“AFK”、
   “hwisp”这类只有作者懂的缩写。
5. 参考仓库 `liuqin-fedora/` 在四个迁移完成后归档或移出工作区；迁移完成前
   保留，但 README 标明“只读参考”。

## 5. `b4` 与上游（P0 搭好，P2 发补丁）

- 具体命令见 [`KERNEL-WORKFLOW.zh-CN.md`](KERNEL-WORKFLOW.zh-CN.md)。
- 先发**不依赖 DTS 的通用修复**（serial、i2c、UFS、glink、of/platform 等），
  再发板级（面板、音频、相机、视频）。
- 每合入一个上游补丁，就在 kernel-ark 的下游提交上标“已上游”，下次 rebase
  不再重复携带。
- 上游化不需要 GitHub fork；`b4` 走邮件或 web 端点即可。

## 6. 旧 GitHub fork（P0 决策）

事实：

- `amil233/linux-sm8450-liuqin` 是 `yzddmr6/linux-sm8450-liuqin` 的 fork，
  最终 source 是 `torvalds/linux`；
- 默认分支 `liuqin-6.17`，有 15 个分支（6.17–7.3-fedora），约 6 GB；
- 它不是空占位，里面可能有旧内核工作。

建议：

1. **先备份**：至少保存分支列表和 `--filter=blob:none` 的 mirror，或把
   `liuqin-7.3-fedora` 等仍在用的分支推到别处；确认没有唯一提交后再删。
2. **优先方案 A（不删）**：保留旧 fork，加 `upstream = torvalds/linux`，
   fetch 后从 `v7.4-rc6` 建 `liuqin-upstream` 分支推上去。GitHub fork 关系
   不影响 `b4`/邮件；如果以后需要干净 fork，再走方案 B。
3. **方案 B（删后重 fork）**：备份 → 删除 → fork `torvalds/linux` → 建
   `liuqin-upstream`。删除后 GitHub 有短期恢复窗口，但不要依赖；分支和
   issue/PR 不会自动回来。
4. 不要为了“fork 网络”先删仓库；真正的上游工作是 `b4` + 主线分支。

## 7. 建议执行顺序

1. **本周**：冻结/备份；更新 `AGENTS.md`/`README.md`；搭好 `b4` 工作流；
   记录旧 fork 分支并做备份。
2. **下一步**：音频调音（stereo）；待机 DTB + 日志。
3. **然后**：视频硬编/硬解；相机前后摄。
4. **并行**：用 `b4` 发通用内核修复；每合入一个就标记。
5. **最后**：旧 fork 删除/重 fork（如果还需要）；参考仓库归档。

每一步的完成标准写在对应小节；没有上机验证的，不要写成“已完成”。
