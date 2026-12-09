# 工作优先级（2026-12-09）

这份文件回答“现在先做什么、后做什么、为什么”。它不记录每天的改动；
当前设备状态看 [`STATUS.zh-CN.md`](STATUS.zh-CN.md)。

## 0. 结论

1. **设备就是测试机。** 出问题直接 fastboot 重刷，不需要为了“防止变砖”过度冻结；
   只要保留一份已知可启动的 boot.img 和对应内核模块即可。
2. **先搭工作流。** `b4` 和 `linux/` 的上游工作流是后续所有补丁的地基，不影响
   设备，先做。
3. **当前迁移三项：音频调音 → 待机 → 视频硬编/硬解。** 相机不是当前目标，
   只作为 backlog。
4. **上游化与迁移并行。** 通用内核修复可以现在用 `b4` 发；板级补丁等 DTS 和
   设备验证。
5. **旧 GitHub fork 已删除，新仓库已就位。** 归档不能解除大于 1 GB 仓库的
   fork 关系，所以旧仓库已删除；新仓库 `amil233/linux-liuqin` 已从
   `torvalds/linux` fork，并设为本地 `linux/` 的 `Github` 远程。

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

| 优先级 | 工作 | 主要收益 | 依赖 | 说明 |
|---|---|---|---|---|
| P0 | `b4`/git 工作流 | 上游化可持续 | `linux/`、邮件或 web 端点 | 见 `KERNEL-WORKFLOW.zh-CN.md` |
| P0 | 旧 fork 已删除、新仓库 `linux-liuqin` 已就位 | 干净的主线 fork | 无 | 代理不做 GitHub 写操作 |
| P1 | 音频调音 | 日常体验最直接 | 设备、原厂调音文件 | 先 stereo，quad 后置 |
| P1 | 待机 | 电池与发热收益大 | DTB 装配、真机电流测试 | DTB 修正和 suspend 日志先做 |
| P2 | 视频硬编/硬解 | 播放/录制体验 | 7.3.8 rebase、Iris 固件 | 单独分支、独立 boot |
| P2（并行） | 通用内核上游 | 长期维护成本下降 | `b4`、主线分支 | 先发不依赖 DTS 的修复 |
| Backlog | 相机全栈 | 前后摄可用 | DTS、libcamera、固件、应用 | 不是当前目标，需要时再排期 |

## 3. 三项迁移

### 3.1 音频调音（P1）

**迁移什么**

- 原厂四声道 Music 调音：Digital PCM 817（0 dB）、Analog 18、DRE、HW Noise Gate
  的 idle/active 值。
- `HiFi.conf` 里“校准已加载才放开音量”的 gate，以及 `liuqin_speaker` 的
  `LibraryConfig` hook。
- 可选：`HiFi-Quad.conf` 和 `50-quad-upmix.conf`（真 4.0 + 立体声上混）。

**不迁移什么**

- psych 的 GNOME 音频定制、`snapshot`/`showtime` 包装、KDE 默认值。
- 未标定就放开硬件音量的写法；安全 gate 保留。

**依赖与测试**

- 原厂调音文件不能公开再分发，只能由用户从自己的 ROM 提取；集成仓只放
  staging 工具和校验和。
- `HiFi-Quad` 依赖 `ASPRX1/2 Slot Position` 这类内核控件；我们当前内核只有
  `set_tdm_slot`，没有这些控件。先做 stereo，quad 等内核补丁。
- 音频改动影响扬声器保护；先小音量、短时间试，出错就重刷/回退。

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

**关于内核 PM 补丁**

- `kernel/device-extras/ipcc-suspend`、`early-wake`、`audio-pm` 是候选补丁，
  psych 自己有过夜失败记录。它们可以作为下一轮实验，不阻塞 DTB 修正和日志。
- 既然设备是测试机，可以按“单独 boot、记录电流、失败重刷”的方式试；不需要
  等到“绝对安全”才动。

**验收**

- 20 分钟、4 小时、整夜待机；记录电流、唤醒原因、是否有 early wake；
- 屏幕、触控、Wi-Fi、音频、充电在唤醒后恢复；
- 失败能通过已知可启动的 boot.img 重刷回滚。

### 3.3 视频硬编/硬解（P2）

**迁移什么**

- Iris2 secure ARP H.264/H.265 编码、H.264 level 下限；
- DRC `HFI_BUF_FW_FLAG_LAST` 修复（修复 seek(0) 死锁）；
- 可选：有界 GMU dump 重试（`0008`）。
- 内核补丁来自 psych `kernel/experiments/linux-7.3.7/media-stack/patches/`，
  以 7.3.7 为基线，需要重放到 7.3.8/Fedora。

**不迁移什么**

- GNOME Showtime 的 `GDK_DISABLE` 包装；KDE 用 GStreamer/FFmpeg/mpv 验证即可。

**依赖与测试**

- secure memory/SMMU 改动 26 个文件，涉及 `arm-smmu-qcom` 和 Iris 固件；
  失败可能导致 GPU/视频不恢复，用独立 boot 测试即可。
- 需要确认 Fedora 的 `linux-firmware` 有匹配的 Iris 固件。
- 先验解码，再验编码；每步保留可回退 boot。

**验收**

- H.264/H.265 硬解、seek(0)、分辨率切换、长时间播放；
- 硬编输出可被播放器解码；
- GPU/视频挂起恢复、无 SMMU fault。

## 4. 相机（backlog，不排期）

相机不是当前目标。需要时再单独排期，迁移内容大致是：

- 前摄 IMX596、后摄 S5KJN1 + GT9764 对焦、IFE680 硬件 ISP、PM8350C 闪光、
  CCI0 上电；
- camcc SM8475 GDSC/RCG、camss SM8475 VFE/CSID 时钟和停流；
- DTS 相机节点、libcamera 配置、前后摄 EEPROM 校准服务。

注意：psych 的用户态是 GNOME/libcamera 组合；KDE 侧要选自己的应用，不要照搬
`liuqin-camera` 包装。相机内核约 2790 行 + DTS + libcamera + 校准，是所有候选里
最大的一块。

## 5. 工作区整理（P0，随迁移推进）

目标：**一个状态页、一个路线图、一套构建/安装/救援文档；参考仓库和归档分开。**

具体动作：

1. `AGENTS.md`：目标保留“三项迁移 + 上游化”；相机放 backlog，不写成当前目标。
2. `README.md`：目录表说明 `linux/` 是主线工作树、`liuqin-fedora/` 是只读参考；
   删除过期数字。
3. `docs/` 只保留：状态、路线图、构建、安装、救援、上游（内核/用户态）。
   日期日志、一次性分析移入 `docs/archive/`，不再维护。
4. 统一术语：第一次出现时解释 DRE、NG、ARP、IFE、DTB、UCM；不用“AFK”、
   “hwisp”这类只有作者懂的缩写。
5. `liuqin-fedora/` 在三项迁移完成后再归档或移出；现在标明“只读参考”。

## 6. `b4` 与上游（P0 搭好，P2 发补丁）

- 具体命令见 [`KERNEL-WORKFLOW.zh-CN.md`](KERNEL-WORKFLOW.zh-CN.md)。
- 先发**不依赖 DTS 的通用修复**（serial、i2c、UFS、glink、of/platform 等），
  再发板级（面板、音频、视频）。
- 每合入一个上游补丁，就在 kernel-ark 的下游提交上标“已上游”，下次 rebase
  不再重复携带。
- 上游化不需要 GitHub fork；`b4` 走邮件或 web 端点即可。

## 7. GitHub 仓库：旧 fork 已删除，新的 `linux-liuqin` 已就位

- 旧 fork `amil233/linux-sm8450-liuqin` 已删除。归档无法让大于 1 GB 的仓库
  离开 fork 网络，所以删除是唯一能腾出名额的做法；15 个分支的 commit 记录
  留在 [`archive/old-github-fork.md`](archive/old-github-fork.md)。
- 新仓库 `amil233/linux-liuqin` 已从 `torvalds/linux` fork，
  本地 `linux/` 的 `Github` 远程指向
  `git@github.com:amil233/linux-liuqin.git`，`origin` 仍是
  `torvalds/linux`。
- 需要展示时，从本地 `linux/` 推 `liuqin-upstream` 分支：
  `git push Github liuqin-upstream`（由用户执行）。
- 代理不执行 `gh repo fork/delete/edit` 或 `git push`，只做本地 commit 和
  命令说明。

## 8. 建议执行顺序

1. **今天/本周**：配好 163 SMTP 和 `b4`；按
   [`UPSTREAM-SURVEY.zh-CN.md`](UPSTREAM-SURVEY.zh-CN.md) 先做在途补丁的
   验证；更新 `AGENTS.md`/`README.md`。
2. **下一步**：音频调音（stereo）；待机 DTB + 日志。
3. **然后**：视频硬编/硬解。
4. **并行**：用 `b4` 发通用内核修复；每合入一个就标记。
5. **相机**：需要时再单独排期。

每一步的完成标准写在对应小节；没有上机验证的，不要写成“已完成”。
