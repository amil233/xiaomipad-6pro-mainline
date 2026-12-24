# 工作优先级（2026-12-24）

当前状态见 [`STATUS.zh-CN.md`](STATUS.zh-CN.md)。

## 结论

1. 设备保留一份已知可启动的 boot.img 和对应内核模块，作为快速回滚资源。
2. 设备内核回到 `kernel-ark` 的 7.3 LTS 稳定线 `liuqin-fedora`；7.4 测试树暂停保留。
3. 迁移顺序：音频调音 → 待机 → 视频 Iris 平台数据。

## 基线

| 项 | 状态 |
|---|---|
| 内核 | kernel-ark `liuqin-fedora`：Fedora `fedora-7.3` / `kernel-7.3.11-0` + 设备提交 |
| 实机当前内核 | `kernel-liuqin-7.4.0-liuqin.ge2cc4662d4a7`（7.4 测试线，待回退） |
| 回退验证 | 7.3.11 CI 产物与实机验证待完成 |
| 根 | Fedora 45 KDE 系统，`userdata` ext4，A 槽启动 |
| 上游 | `linux/master` 跟随 `torvalds/linux`；板级草稿 `liuqin-sm8475`；设备回退线 `kernel-ark/liuqin-fedora`，7.4 测试线 `linux/liuqin-7.4-test` 暂停 |
| 工具 | `b4` 在 `~/.local/bin/b4`，流程见 `KERNEL-WORKFLOW.zh-CN.md` |

## 优先级

| 优先级 | 工作 | 主要收益 | 依赖 |
|---|---|---|---|
| P0 | 上游工作流（`b4`/git） | 上游化可持续 | `linux/`、邮件配置 |
| P1 | 音频调音 | 日常体验 | 设备、原厂调音文件 |
| P1 | 待机 | 电池与发热 | DTB 装配、真机电流测试 |
| P2 | 视频（7.4 iris） | 播放（编码按 7.4 iris 实际支持） | 7.4 iris、Iris 固件 |
| P2（并行） | 通用内核上游 | 长期维护成本 | `b4`、主线分支 |

## 迁移记录

### 音频调音（P1）

- 已迁移原厂四声道 Music 调音：Digital PCM 817（0 dB）、Analog 18、DRE、
  HW Noise Gate 的 idle/active 值；`HiFi.conf` 的校准 gate 和
  `liuqin_speaker` 的 `LibraryConfig` hook。可选迁移 `HiFi-Quad.conf` 和
  `50-quad-upmix.conf`。
- 原厂调音文件由用户从自己的 ROM 提取；集成仓保存 staging 工具和校验和。
  内核已具备 `set_tdm_slot` 和 liuqin TDM 策略，stereo 链路已接入；quad 按内核
  补丁继续推进。
- 验证项：四声道/音乐/视频/低音量 `speaker-test` 正常；
  `Speaker Calibration Loaded` 为 1，`amixer` 读回 817/18/DRE/NG；破音、反复限幅、
  过热检查通过。
- 安全 gate 保留，标定后放开硬件音量。

### 待机（P1）

- 已迁移 `tools/liuqin-standby-dt.py` 的 5 项 DTB 修正：ABL overlay sink 的
  `#clock-cells`、crypto/PMU 关闭、CAMCC 去掉 `interconnects`、四路面板
  regulator 去掉 `always-on`；以及 `tools/suspend-log` 的通用采集器。
- 回滚候选 PM 补丁 `ipcc-suspend`、`early-wake`、`audio-pm` 在单独 boot 实验中
  验证。
- 验证项：20 分钟、4 小时、整夜待机记录电流/唤醒原因/early wake；屏幕、触控、
  Wi-Fi、音频、充电唤醒后恢复；保留已知可启动 boot.img 作为回滚资源。

### 视频（P2）

- 方案：SM8450 采用 7.4 主线 iris 框架和平台数据。
- 固件：Fedora `linux-firmware` 提供 Iris `vpu20_4v.mbn`。
- 验证项：H.264/H.265 硬解、seek(0)、分辨率切换、长时播放、GPU/视频挂起恢复、
  SMMU fault 检查；编码结果按 7.4 iris 实际支持记录。
- KDE 验证使用 GStreamer/FFmpeg/mpv。

## 执行顺序

1. 推送 `kernel-ark/liuqin-fedora`，运行 `liuqin.yml` CI；再运行集成仓
   `fedora-rootfs`，生成并刷入 7.3.11 的 `boot.7z` / `rootfs.7z`，完成回退验证。
2. 按 `UPSTREAM.zh-CN.md` 推进板级草稿和通用补丁；发送/推送由用户执行。
3. 按音频调音（stereo）、待机 DTB + 日志、视频（7.4 iris）的顺序完成实机验证。
4. 将每一步的实机验证结果更新到 `STATUS.zh-CN.md`。
