# 用户态上游化方案（UCM / 传感器 / 拓扑 / 固件 / Fedora）

状态：2026-12-07 起草，未执行。本文记录“怎么把这些东西送回上游”，
不重复设备现状。内核侧见 [`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md) 和
[`UPSTREAM-KERNEL.zh-CN.md`](UPSTREAM-KERNEL.zh-CN.md)。

> 硬约束来自工作区 `AGENTS.md`：不在本机编内核/镜像、不 push。用户态的
> meson/ninja 编译和 `fedora:45` 容器测试不受这条限制；真正发 PR/MR、发信、
> push 都由用户执行。

## 0. 一页结论

- **可行，技术上没有拦路虎。** 难点是流程和 review 周期，不是代码量。
- **顺序**：UCM2 → `iio-sensor-proxy`/`hexagonrpc` 补丁 → Fedora 打包
  → `audioreach-topology` / `linux-firmware`。不要四件事一起开。
- **先做 UCM2**：两个配置文件、已真机验证、不依赖内核 DTS 上游，最容易
  拿到第一个 upstream 结果。
- **最终目标**：集成仓不再维护发行版应该提供的二进制和配置；设备包里只留
  这台机器特有的 ROM 数据、固件和少量 udev/polkit 规则。

## 1. 项目地图

| 项目 | 是什么 | 托管 / 提交方式 | 我们交什么 |
|---|---|---|---|
| `alsa-ucm-conf` | ALSA 板级 UCM2 配置 | [GitHub PR](https://github.com/alsa-project/alsa-ucm-conf)，讨论在 `alsa-devel` | `conf.d/sm8450/Xiaomi-Pad-6-Pro.conf` + `Qualcomm/sm8450/.../HiFi.conf` |
| `iio-sensor-proxy` | D-Bus 传感器代理 | [GitLab MR](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy) | 本地 8 个补丁里的独有部分；先参与在途 MR |
| `hexagonrpc` | FastRPC/SSC 用户态桥 | [GitHub PR](https://github.com/linux-msm/hexagonrpc)，要求 sign-off | 2 个补丁，先和 PR #31 对账 |
| `audioreach-topology` | AudioReach m4 拓扑 | [GitHub PR](https://github.com/linux-msm/audioreach-topology) | `liuqin-speakers.m4` |
| `linux-firmware` | 内核固件树 | [邮件列表](https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git)，`git send-email` | 生成的 `Xiaomi-Pad-6-Pro-tplg.bin` + `WHENCE` |
| Fedora `iio-sensor-proxy` | 发行版打包 | [dist-git](https://src.fedoraproject.org/rpms/iio-sensor-proxy) / Bugzilla | 开 SSC 的 spec/RFE |
| Fedora `hexagonrpc`/`libssc` | 发行版打包 | Bugzilla Review Request / COPR | 新包或 COPR |

## 2. UCM2 → `alsa-ucm-conf`

### 2.1 为什么先做它

- 两个文件，纯配置，不依赖内核 DTS 上游；
- 已经在本机真机验证（外放、录音、耳机路径）；
- 维护者收新硬件 UCM 的流程成熟，review 周期相对短；
- 合入后 Fedora/Ubuntu 的 `alsa-ucm-conf` 包自然带上，集成仓可以删副本。

### 2.2 上游要求

- 目录结构：`ucm2/conf.d/<CardDriver>/<CardLongName>.conf` +
  `ucm2/Qualcomm/<CardDriver>/<CardLongName>/HiFi.conf`。本机
  `CardDriver=sm8450`、`CardLongName=Xiaomi-Pad-6-Pro`，来源见
  [UCM 入口文件](../device/ucm2/conf.d/sm8450/Xiaomi-Pad-6-Pro.conf#L5)。
- 新硬件 PR 要带 `alsa-info.sh --no-upload` 的输出，validator 用它模拟这块卡；
  上游 README 明确写了这条。
- 用 UCM validator（`alsa-tests/python/ucm-validator`）跑一遍；上游 CI 也会跑。
- 不要 `BootSequence` 里 cset 不存在的控件：一个失败会让整个 profile 打不开。
  我们的文件已经用 `If.*` 做了 guard，保持这个写法。

### 2.3 具体步骤

1. Fork `alsa-project/alsa-ucm-conf`，看一个现成的高通板级文件（例如
   `ucm2/conf.d/sc8280xp/Lenovo-ThinkPad-X13s.conf`）对齐 `Syntax`、缩进、
   `Comment` 和 `SectionDevice` 写法。本地是 `Syntax 4`，新文件按上游当前
   习惯决定是否升到 `Syntax 7`。
2. 复制 [conf.d 文件](../device/ucm2/conf.d/sm8450/Xiaomi-Pad-6-Pro.conf#L1)
   和 [HiFi.conf](../device/ucm2/Qualcomm/sm8450/Xiaomi-Pad-6-Pro/HiFi.conf#L1)。
   拆成两个 commit：入口一个，HiFi 一个。
3. 在设备上生成 `alsa-info`：

   ```sh
   alsa-info.sh --no-upload > alsa-info-liuqin.txt
   ```

4. 用 validator 跑：

   ```sh
   git clone https://github.com/alsa-project/alsa-tests
   python3 alsa-tests/python/ucm-validator/ucm-validator.py --help
   # 按 README 把 alsa-info 作为模拟卡输入；具体参数以脚本为准
   ```

5. 开 PR。描述里写：
   - 机器：Xiaomi Pad 6 Pro（liuqin），SM8475；
   - 内核：kernel-ark `liuqin-fedora`，7.3.8 + 设备提交；
   - card driver/longname：`sm8450` / `Xiaomi-Pad-6-Pro`；
   - 验证过的 use case：Speaker 播放、Mic 录音、耳机；哪些没验；
   - 为什么没有导出硬件音量：CS35L41 保护 DSP 尚未标定，UCM 先把增益压到
     安全值；这是设备安全策略，不是漏配。
6. 预期 review：文件名、`Syntax`、`Comment` 措辞、`SectionDevice` 的
   `PlaybackPCM`/`CapturePCM` 写法；可能要求把 `Qualcomm/` 下的文件改成
   上游偏好的通用名。照着改，不要争。

### 2.4 完成标准

- PR 合入 `alsa-ucm-conf`；
- 集成仓删除 `device/ucm2` 副本，改为依赖发行包；
- CI 里保留一个 UCM 语法检查（validator 或 `alsaucm` dump）。

### 2.5 风险

- 维护者可能要求等 liuqin DTS 上游；UCM 本身不依赖 DTS，可以解释这是
  下游内核也能用的板级配置。若被拒，等 DTS 合入后再发，不会白做。
- 安全静音/未标定的说明可能被要求写得更清楚；照实写。

## 3. `iio-sensor-proxy`

### 3.1 先对账在途 MR

| 在途 | 内容 | 与本地补丁的关系 |
|---|---|---|
| `!414` | 向所有 client 广播 `Has*` 可用性 | ≈ 本地 0006 |
| `!415` | 把 discovery 挪到 D-Bus 之前，消掉启动竞态 | 覆盖 0003/0005/0007 要解决的问题 |
| `!410` | 退出前先断 udev，避免重入 | ≈ 本地 0010 |
| `hexagonrpc` PR #31 | 可写 overlay + `registry/sns_reg_version` | 部分覆盖 0001 |

先做**验证者**：在 `fedora:45` 容器里按
[`tools/build-liuqin-sensors-rpm.sh`](../tools/build-liuqin-sensors-rpm.sh#L139)
的方式编 `iio-sensor-proxy`（`-Dssc-support=enabled`），跑 `meson test`，
再上机跑 `monitor-sensor`，把结果贴到在途 MR。维护者更欢迎“我在这块板上
验证了你的补丁”，而不是“我又发了一套竞争实现”。

### 3.2 本地补丁的取舍

| 补丁 | 主题 | 处理 |
|---|---|---|
| 0001 | hexagonrpcd 暴露 registry 版本兄弟文件 | 先看 PR #31；被覆盖就撤 |
| 0002 | `sns_registry` 属性 shim | 本地独有；单独发，说明为什么不再做白名单 |
| 0003 | 预占位冷插 | 若 `!415` 覆盖就撤 |
| 0004 | SSC 加速度轮询串行化 | 本地独有；单独发 |
| 0005 | 释放取消 pending claim | 若 `!415` 覆盖就撤 |
| 0006 | 广播传感器可用性 | 若 `!414` 合并就撤 |
| 0007 | 冷插门测试 | 测试补丁，通常不单独上游；作为 MR 的验证材料 |
| 0008 | SSC 环境光轮询串行化 | 本地独有；单独发 |
| 0009 | 光感发现错误上报 | 本地独有；单独发 |
| 0010 | 关闭前静默回调 | 若 `!410` 合并就撤 |

### 3.3 构建与测试

```sh
# 用户态编译，允许在容器里做；不涉及内核/镜像
sh tools/fedora-container.sh 'sh tools/build-liuqin-sensors-rpm.sh build'

# 在容器里跑项目测试
meson test -C out/fedora-sensors/work/iio-sensor-proxy
```

需要 root + D-Bus 的 integration test 用 `dbus-run-session`。真机回归至少覆盖：
冷启动后 `monitor-sensor` 出现代理、加速度计有方向、环境光有数、旋转桌面。

### 3.4 commit message / MR 描述

- 去掉 “liuqin/这块平板/从参考项目移植” 的表述，改成通用现象 + 根因 + 修法；
- 一个 commit 只做一件事；
- MR 描述写复现步骤、日志、测试命令；有硬件就写硬件，没有就写“未在硬件上验证”；
- 不把设备专用的 udev/polkit/unit 塞进 MR，除非项目明确要通用机制。

### 3.5 完成标准与风险

完成标准：独有补丁合入；在途 MR 合并后删本地补丁；Fedora 包不再需要自编
二进制。

风险：项目在动，review 可能慢；有些补丁会被认为“设备特定”，需要重写成
通用描述；上游可能要求把冷插/轮询逻辑放到 libssc 或 hexagonrpc，而不是
代理里。

## 4. `hexagonrpc`

- 仓库要求 `Signed-off-by`，PR 描述用英文；
- 先看 PR #31 是否覆盖 `sns_reg_version`；如果覆盖，撤本地 0001，只留差异；
- 0002（`sns_registry` 属性 shim）单独发；说明它是“把属性请求变成空串”
  的兼容 shim，不是通用属性桥；
- 如果维护者建议改到 registry 解析层，按建议重做，不要坚持原补丁形状。

## 5. Fedora：`libssc` / `hexagonrpc` / `iio-sensor-proxy`

### 5.1 依赖链

```
libssc / hexagonrpc 进 Fedora  →  iio-sensor-proxy 开 SSC  →  删掉自编二进制
```

Fedora 的 `iio-sensor-proxy` spec 是 `-Dssc-support=disabled`；Debian/Ubuntu
arm64 是 `enabled`。这是“为什么 Ubuntu 的二进制能看 SSC、Fedora 的不能”的
根本原因。Fedora 要开 SSC，前提是树里有 `libssc`；`libssc` 又和
`hexagonrpc` 一起维护。

### 5.2 过渡：COPR

- 先确认 Fedora 是否已有 `libssc`/`hexagonrpc`；没有就做 COPR；
- COPR 不需要 sponsor，能立刻给用户装，也是后面 Review Request 的草稿；
- spec 要点：`meson`、`%meson -Dssc-support=enabled`（对 iio-sensor-proxy）、
  `Requires: libssc`、`Requires: libqmi`/`libqrtr-glib`/`protobuf-c`；
- 不要在 COPR 里替换 Fedora 的 `iio-sensor-proxy` 文件；只提供二进制和 drop-in。

### 5.3 Fedora Review Request

- 新包走 Bugzilla `Review Request`，找一个 sponsor；
- 用 `fedora-review` 跑一遍，处理 `rpmlint` 警告；
- 包名、License、`%files`、systemd 宏按 Fedora 规范；
- 时间不可控，1–3 个月很正常；COPR 可以先顶着。

### 5.4 RFE：`-Dssc-support=enabled`

给 `iio-sensor-proxy` 提 RFE 或 dist-git PR：

- 只对 aarch64 开 SSC，避免影响 x86；
- `Requires: libssc`（如果 libssc 已进 Fedora）；
- 附上设备验证结果和在途 MR 链接；
- 如果 Fedora 维护者认为 SSC 不该在发行版开，保留 COPR，不强推。

### 5.5 完成标准

Fedora 的 `iio-sensor-proxy` 自带 SSC 后，`liuqin-sensors` 只保留 ROM 数据和
设备规则；最终连规则也上游化成通用机制。

## 6. `audioreach-topology` + `linux-firmware`

### 6.1 topology

- 先开 issue，附上 [`liuqin-speakers.m4`](../device/audio-topology/liuqin-speakers.m4)
  和 card name；问维护者是否接受板级 topology、放在哪个目录；
- 维护者可能要求 card name 稳定 / 有上游 DTS user；如果没有，先等 UCM 和
  DTS，不要硬发；
- 合入后集成仓删本地 m4 和 `upstream/` 子集。

### 6.2 firmware

- `linux-firmware` 是邮件列表流程，不是 GitHub PR；
- 先发一封“proposal”邮件，附 `WHENCE` 条目、许可证（本 topology 来自
  BSD-3-Clause 的 m4）、生成方式和大小；
- 维护者同意后再 `git format-patch` + `git send-email`，二进制用
  `--binary`；
- 路径按最终 card name 定，通常是 `qcom/sm8450/Xiaomi-Pad-6-Pro-tplg.bin`；
- 如果 license/再分发有问题，保留设备包安装，不强求 linux-firmware。

### 6.3 顺序

UCM2 合入 → card name 稳定 → topology issue/PR → firmware 邮件。不要反过来。

## 7. 不要上游化的东西

| 项 | 原因 |
|---|---|
| 设备专用的 systemd unit / udev / polkit | 先看 `iio-sensor-proxy`/`hexagonrpc` 是否愿意收通用机制；设备规则留在设备包 |
| ROM registry、`sns_reg.conf`、校准文件 | 厂商数据，不能进上游源码 |
| Fedora 的打包脚本、COPR spec | 发行版工作，留在 Fedora dist-git/COPR |
| 本地安全静音/未标定策略 | 可以写进 UCM 注释；不要伪装成通用策略 |
| 内核侧 topology 二进制 | 走 `linux-msm/audioreach-topology` + `linux-firmware`，不进内核 |

## 8. 可行性与时间

| 项 | 技术难度 | 流程难度 | 现实预期 |
|---|---|---|---|
| UCM2 | 低 | 低–中 | **高**，最值得先做；准备 1–2 天，review 2–6 周 |
| `iio-sensor-proxy` 独有补丁 | 中 | 中 | 中高；准备 1–2 周，review 1–3 个月 |
| `hexagonrpc` | 低–中 | 中 | 中；PR #31 先协调 |
| Fedora `libssc`/`hexagonrpc` | 低 | 中–高（sponsor） | 中；1–3 个月 |
| Fedora SSC RFE | 低 | 中 | 中；取决于打包依赖 |
| topology | 中 | 中 | 中；等 card name/DTS |
| `linux-firmware` | 中 | 中–高（许可证） | 中；放最后 |

## 9. 第一个 PR 检查清单（UCM2）

- [ ] fork `alsa-project/alsa-ucm-conf`
- [ ] 看一个现成的高通板级文件，确认 `Syntax`/目录/缩进
- [ ] 两个文件放对位置，拆两个 commit
- [ ] `alsa-info.sh --no-upload` 输出准备好
- [ ] UCM validator 跑过，没有语法/控件错误
- [ ] PR 描述写清机器、内核、card id、验证过的 use case
- [ ] 订阅 `alsa-devel`，看 review
- [ ] 合入后删集成仓副本，CI 加 validator

## 10. 参考

- [alsa-ucm-conf](https://github.com/alsa-project/alsa-ucm-conf)
- [alsa-tests / ucm-validator](https://github.com/alsa-project/alsa-tests/tree/master/python/ucm-validator)
- [iio-sensor-proxy](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy)
- [hexagonrpc](https://github.com/linux-msm/hexagonrpc)
- [audioreach-topology](https://github.com/linux-msm/audioreach-topology)
- [linux-firmware](https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git)
- 传感器排查记录：[`archive/SENSOR-ISSUE.zh-CN.md`](archive/SENSOR-ISSUE.zh-CN.md)
- 内核侧计划：[`UPSTREAM.zh-CN.md`](UPSTREAM.zh-CN.md)、
  [`UPSTREAM-KERNEL.zh-CN.md`](UPSTREAM-KERNEL.zh-CN.md)
