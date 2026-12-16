# docs/archive —— 历史记录

**这里的文档不再维护，也不构成任务。** 保留它们是为了留下失败记录和结论
变化的过程。里面的提交号、镜像哈希、分区号和 ROM 版本都是写作当时的值，
现在未必成立。当前事实只看：

- [`../STATUS.zh-CN.md`](../STATUS.zh-CN.md) —— 设备现状
- [`../INSTALL.zh-CN.md`](../INSTALL.zh-CN.md) —— 刷机、更新、回滚
- [`../BUILD.zh-CN.md`](../BUILD.zh-CN.md) —— 从源码到可刷产物

## 2026-11-24 精简时归档

安装方式和分区布局定下来之后，下面这些文档不再作为依据，整体移到这里：

| 文件 | 原来是什么 |
|---|---|
| `status-2026-11-24.zh-CN.md` | 旧的状态文档（含安装器历史、决策记录和大量哈希） |
| `FEATURES.zh-CN.md` | 指纹/相机/快充/Waydroid 的细节 |
| `display.md` | 显示点亮的排查记录 |
| `AUDIO.zh-CN.md` | 外放 TDM 的调试记录 |
| `userspace-port.md` | 从参考项目 v0.6.0 到 v0.8.0 的取舍提案 |
| `kernel-v73-divergence.md` | 内核相对 7.3 的偏离清单和 7.4 合并预演 |

## 2026-12-07 精简时归档

| 文件 | 原来是什么 |
|---|---|
| `SENSOR-ISSUE.zh-CN.md` | 传感器链排查过程；11-28 已解决，结论已并入 `STATUS.zh-CN.md` |

## 2026-12-16 精简时归档

顶层只保留 STATUS、ROADMAP、BUILD、INSTALL、RESCUE、KERNEL-WORKFLOW、
UPSTREAM 七份核心文档；以下专项/带日期文档移到这里，不再维护：

| 文件 | 原来是什么 |
|---|---|
| `7.4-FULL-PORT.zh-CN.md` | 7.3→7.4 全量 forward-port 清单、测试树流程和例外 |
| `BOARD-SERIES.zh-CN.md` | liuqin 天马/CSOT 变体、面板/触摸固件与 DTS 拆分 |
| `SM8475-PREREQ.zh-CN.md` | SM8475 SoC 前置审计（复用/在途/要写） |
| `LIUQIN-UPSTREAM-PLAN.zh-CN.md` | liuqin 上游化分阶段提交计划 |
| `UPSTREAM.zh-CN.md` | 2026-12-07 旧版面板/传感器/音频详细计划；当前入口是 `../UPSTREAM.zh-CN.md` |
| `UPSTREAM-KERNEL.zh-CN.md` | 逐条补丁的上游评估与判断依据 |
| `UPSTREAM-USERSPACE.zh-CN.md` | UCM / 传感器用户态 / 拓扑 / 固件的上游方案 |
| `UPSTREAM-COLLAB.zh-CN.md` | 其他人的在途工作与复用决策 |
| `FULL-PORT-AUDIT.zh-CN.md` | 全量 7.4 port 的上游回归审计 |
| `CHANGE-REVIEW.zh-CN.md` | 7.4 测试树逐文件改动审查 |
| `CI-FAILURE-2026-12-12.zh-CN.md` | 7.4 test CI 失败原因与修复记录 |
| `DISPLAY-BONDED-PLL.zh-CN.md` | bonded dual-DSI 黑屏与 `PLL_SYSTEM_MUXES` 写入时机分析 |
| `ABL-DTB-IDENTITY.zh-CN.md` | ABL 根 compatible / `qcom,cape` 表项限制和装配实验 |
| `INITRAMFS-REVIEW.zh-CN.md` | initramfs 逐段审查与修复记录 |
| `MISSING-SUPPORT.zh-CN.md` | 7.4 测试树尚未加入的驱动/功能清单 |
| `KERNEL-UPDATE.zh-CN.md` | 实机只更新内核和 RPM 的旧说明（已并入 `../INSTALL.zh-CN.md`） |
| `USB-RESCUE-NO-UDC.zh-CN.md` | stage-1 no UDC / sync_state pending 诊断 |
| `USB-TRANSFER.zh-CN.md` | stage-1 救援 shell 的 USB 文件传输方法（`../RESCUE.zh-CN.md` 引用） |
| `AI-SKILLS-NOTES.zh-CN.md` | 已移除的 Sasha Levin kernel agent skills 笔记；有效规则已并入 `AGENTS.md` |

### kernel-ark 本地说明（2026-12-16 从内核仓迁出）

这两份原在 `kernel-ark/` 根目录，属于本地维护笔记而非上游代码；已从
kernel-ark 提交历史中移除，原内容保存在这里：

| 文件 | 内容 |
|---|---|
| [`kernel-ark/liuqin-migration.md`](kernel-ark/liuqin-migration.md) | Driver migration to kernel-ark `fedora-7.3`：Series A–F 设备提交清单和验收 |
| [`kernel-ark/rebase-notes.txt`](kernel-ark/rebase-notes.txt) | `liuqin-fedora` orphan 快照的基座、升级历史和重放步骤 |

## 参考项目旧文档（`reference-v0.6.0/`）

这一组是 2026 年从 `liuqin-6.17test`（yzddmr6）v0.6.0 分出来时保留的旧文档：
双语 README、BUILD/INSTALL-TESTING/FLASHING、STAGE2、CAMERA/FINGERPRINT/
FASTCHARGE/WAYDROID 的中文版。它们描述的是**参考项目**（6.17 内核、
`OS2.0.6.0` ROM、256GB 开发机、B 槽/双系统），**不是本机**。

保留原因只有一个：追溯"用户态骨架从哪来"。里面的容量、槽位、ROM、内核、
版本号一律不得引用；本机事实只认上面列出的现行文档。

## 索引

| 文件 | 是什么 | 现在的价值 |
|---|---|---|
| `kernel-version-upgrade-full.md` | 6.17→7.3 逐级升级全程、每次冲突与 CI 失败的原始记录，以及参考项目 v0.6.1/v0.6.2/v0.7.0/v0.8.0 各批移植的评估 | 升级流程与判读教训；**其中 v0.7.0/v0.8.0 批次已作废** |
| `display-panel-checklist.md` | 天马面板全量问题清单（B–I 共 60 余项打勾排除） | 排除法清单本身可复用 |
| `display-blackout-plan.md` | 7.0 黑屏的标准流程排查方案与 W1/W2 结果 | W1 的两条判级结论（init 序列一致、slice-per-pkt 差异）仍有效 |
| `display-driver-plan.md` | 显示驱动分层计划与判定树 | 分层判据仍可参考 |
| `display-driver-repair-plan.md` | 新旧两份面板驱动的差异复核，含"desc 选型不透明"的取证 | desc 选择规则与 ~10 s 复位的记录；**"不打印 desc"一条已被推翻**，现驱动会打印 `panel desc:` |
| `display-617-tianma-lit.md` | 6.17 天马面板点亮时的权威配置记录（可逐位复现） | §2 的黄金值、§4 的 bootargs、§5 的 desc 字段、§8 的观测与陷阱 |
| `known-wrong-changes.md` | 已证伪的显示改动与判读陷阱登记表（W1–W8、R 系列） | 每条"错在哪"的理由；改显示前必读 |
| `diff-308065ef-vs-head.md` | 基线镜像与当时 HEAD 的源码差异审计 | 曾经"唯一能改变显示路径"的候选也失败了，这条路线已关闭 |
| `migration-7.0.md` | 6.17→7.0 迁移的状态记录与真机首测手册 | RAM 启动流程与失败决策树 |
| `triage-2026-10.md` | 早期现场报告分诊（安装后自动进 fastboot、蓝牙 BR/EDR） | 分诊方法 |
