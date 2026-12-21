# 工作优先级（2026-12-21）

当前状态看 [`STATUS.zh-CN.md`](STATUS.zh-CN.md)。

## 结论

1. 设备是测试机：保留一份已知可启动的 boot.img 和对应内核模块即可快速回退。
2. 设备内核在 `linux/liuqin-7.4-test`（有序覆盖主线）；kernel-ark 只作回退。
3. 当前迁移顺序：音频调音 → 待机 → 视频硬编/硬解。相机是 backlog，不排期。

## 基线

| 项 | 状态 |
|---|---|
| 内核 | linux `liuqin-7.4-test`：主线 `v7.4`（`87b69755`，2026-12-20）+ 有序设备补丁 |
| 根 | Fedora 45 KDE Plasma Desktop Edition，`userdata` ext4，A 槽启动 |
| 上游 | `linux/master` 跟随 `torvalds/linux`；板级草稿 `liuqin-sm8475`；测试树 `liuqin-7.4-test` |
| 工具 | `b4` 在 `~/.local/bin/b4`，流程见 `KERNEL-WORKFLOW.zh-CN.md` |

## 优先级

| 优先级 | 工作 | 主要收益 | 依赖 |
|---|---|---|---|
| P0 | 上游工作流（`b4`/git） | 上游化可持续 | `linux/`、邮件配置 |
| P1 | 音频调音 | 日常体验 | 设备、原厂调音文件 |
| P1 | 待机 | 电池与发热 | DTB 装配、真机电流测试 |
| P2 | 视频硬编/硬解 | 播放/录制 | 7.3.8 基座、Iris 固件 |
| P2（并行） | 通用内核上游 | 长期维护成本 | `b4`、主线分支 |
| Backlog | 相机 | 前后摄可用 | DTS、libcamera、固件、应用 |

## 三项迁移

### 音频调音（P1）

- 迁移原厂四声道 Music 调音：Digital PCM 817（0 dB）、Analog 18、DRE、
  HW Noise Gate 的 idle/active 值；`HiFi.conf` 的校准 gate 和
  `liuqin_speaker` 的 `LibraryConfig` hook。可选迁移 `HiFi-Quad.conf` 和
  `50-quad-upmix.conf`。
- 原厂调音文件不能公开再分发，由用户从自己的 ROM 提取；集成仓只放 staging
  工具和校验和。当前内核只有 `set_tdm_slot`，先做 stereo，quad 等内核补丁。
- 验收：四声道/音乐/视频/低音量 `speaker-test` 正常；
  `Speaker Calibration Loaded` 为 1，`amixer` 读回 817/18/DRE/NG；无破音、
  无反复限幅、无过热。
- 安全 gate 保留，未标定不放开硬件音量。

### 待机（P1）

- 迁移 `tools/liuqin-standby-dt.py` 的 5 项 DTB 修正：ABL overlay sink 的
  `#clock-cells`、crypto/PMU 关闭、CAMCC 去掉 `interconnects`、四路面板
  regulator 去掉 `always-on`；以及 `tools/suspend-log` 的通用采集器。
- 候选 PM 补丁 `ipcc-suspend`、`early-wake`、`audio-pm` 单独 boot 实验，
  不阻塞 DTB 修正和日志。
- 验收：20 分钟、4 小时、整夜待机记录电流/唤醒原因/early wake；屏幕、触控、
  Wi-Fi、音频、充电唤醒后恢复；失败可刷回已知 boot.img。

### 视频硬编/硬解（P2）

- 迁移：Iris2 secure ARP H.264/H.265 编码、H.264 level 下限、DRC
  `HFI_BUF_FW_FLAG_LAST` 修复（修复 seek(0) 死锁）、可选有界 GMU dump 重试。
  内核补丁以 psych 的 7.3.7 `media-stack` 为基础重放到 7.3.8/Fedora。
- 先验解码再验编码；确认 Fedora `linux-firmware` 有匹配 Iris 固件；涉及
  `arm-smmu-qcom` 和 Iris 固件的 26 个文件，独立 boot 测试。
- 验收：H.264/H.265 硬解、seek(0)、分辨率切换、长时播放正常；硬编输出可
  解码；GPU/视频挂起恢复、无 SMMU fault。
- KDE 验证用 GStreamer/FFmpeg/mpv，不照搬 GNOME Showtime 包装。

## 相机（backlog）

需要时再排期：前摄 IMX596、后摄 S5KJN1 + GT9764 对焦、IFE680 ISP、
PM8350C 闪光、CCI0 上电；camcc SM8475 GDSC/RCG、camss SM8475 VFE/CSID；
DTS 相机节点、libcamera 配置、EEPROM 校准服务。KDE 侧选择自己的应用，
不照搬 `liuqin-camera` 包装。相机内核约 2790 行 + DTS + libcamera + 校准。

## 执行顺序

1. 跑 `linux/liuqin-7.4-test` CI 和集成仓 `fedora-rootfs`，一次刷机验证主线内核 + KDE Edition 用户态；继续处理 ABL 根 compatible。
2. 按 `UPSTREAM.zh-CN.md` 推进板级草稿和通用补丁；发送/推送由用户执行。
3. 依次迁移音频调音（stereo）、待机 DTB + 日志、视频硬编/硬解。
4. 每一步上机验证后再更新 `STATUS.zh-CN.md`。
