# liuqin 7.4 test CI 失败分析与修复（2026-12-12）

## 失败

- workflow：`liuqin kernel`
- run：`48963222296`
- commit：`8f041bd21173`（旧测试树）
- 失败步骤：**Configure**
- 错误：

```text
the test display configuration lost: CONFIG_DRM_MSM=y
```

还没有进入内核编译。

## 根因

arm64 defconfig：

```text
CONFIG_DRM=m
CONFIG_DRM_MSM=m
CONFIG_QCOM_OCMEM=m
```

`drivers/gpu/drm/msm/Kconfig`：

```kconfig
config DRM_MSM
	tristate
	...
	depends on QCOM_OCMEM || QCOM_OCMEM=n
```

测试配置把 `CONFIG_DRM_MSM=y` 覆盖成 built-in，但 `QCOM_OCMEM=m` 仍
满足“depends on m”的约束，`olddefconfig` 会把 `DRM_MSM` 降回 `=m`。
于是断言 `CONFIG_DRM_MSM=y` 失败。

这不是 DSI/panel 代码错误，而是 **Kconfig 依赖把 built-in 降级**。

## 修复

`liuqin/config/liuqin-test.config`：

```text
# CONFIG_QCOM_OCMEM is not set
CONFIG_QCOM_LLCC=y
```

OCMEM 在 liuqin 上不使用；关掉后 `DRM_MSM=y` 才能保持。

同时修了 workflow 的断言路径：原来 `assert_option` 在 runner 的
`$GITHUB_WORKSPACE` 目录里 `grep .`，所以 `SCSI_UFSHCD`、`TYPEC`、
`USB_GADGET` 被误报“not in this tree”；现在搜索 `$tree`。

commit：`d7ed03e1233e`。

## 验证

- 本地只做了静态 Kconfig 分析，没有编译；
- 下一条 CI 需要 push `d7ed03e1233e`；
- 预期 Configure 通过，随后才会暴露真正的编译/API 错误。

## 注意

失败 run 对应旧 commit `8f041bd21173`，不是当前 HEAD；当前 HEAD 已包含
bonded DSI 的一行修复和本次 config 修复。

## 第二次 run：成功，但仍有 notice

- run：`48964413958`
- commit：`d7ed03e1233e`
- 结论：success
- 产物：
  - `boot.7z`（47 MB）
  - `liuqin-kernel-<sha>`（148 MB）
- notice：

```text
USB_GADGET is not in this tree; not asserted
TYPEC is not in this tree; not asserted
PINCTRL_SM8475 is not in this tree; not asserted
SCSI_UFSHCD is not in this tree; not asserted
```

原因：

- `SCSI_UFSHCD`、`TYPEC`、`USB_GADGET` 是 **menuconfig**，不是 `config`；
  `assert_option` 只匹配 `^config`，所以误报。
- `PINCTRL_SM8475` 本来就不该在测试树里；liuqin 用 SM8450 TLMM。

## 工作流精简（commit `9dbb6b66637f`）

- `assert_option` 改为匹配 `^(menu)?config`；
- 从 `liuqin.config` 删除 `CONFIG_PINCTRL_SM8475=y`；
- 从 assertion 列表删除 `PINCTRL_SM8475`；
- `Build` 只编 `Image` + liuqin DTB，不再编 `modules`；
- 删除 `Package the module tree`；
- 删除 `Apply the device queue`（本分支没有 queue）；
- 删除第二个 artifact `liuqin-kernel-<sha>`；
- 只保留一个可刷产物 `boot.7z`；为了实机更新内核，里面重新加入匹配的
  `kernel-liuqin-*.aarch64.rpm`（不是第二个 artifact）。
- Report 只读 build tree 的 `kernel.release`。

这样 CI 的输入/输出变成：

```text
Image + liuqin.dtb
        │
        ▼
boot.img
        │
        ▼
boot.7z（唯一 artifact，内含 boot.img + kernel-liuqin RPM）
```

## 第三次：RPM 步骤找不到 kernel artifact

错误：

```text
build-liuqin-kernel-rpm: no consistent kernel artifact
```

原因不是 artifact 内容不对，而是路径：

- workflow 把 `out/kernel` / `out/kernel-modules` 用 **绝对路径 symlink**
  放进 `project/ci/liuqin-kernel-<sha>/`；
- `fedora-container.sh` 只把集成仓挂到 `/work`；
- 容器里 symlink 指向 runner 的 `/home/runner/.../out/...`，不存在，
  所以 `resolve_kernel_artifact` 找不到一致的 artifact。

修复：

- 不再 symlink；
- 只把 RPM 真正需要的文件复制进 `project/ci/...`：
  - `kernel/build-info.json`
  - `kernel-modules/modules.tar`
  - `kernel-modules/modules.manifest`
  - `kernel-modules/kernel.release`
  - `kernel-modules/kernel.commit`

commit：`88cf2315c51c`。

这个修复保持了“容器只挂 /work”的边界，没有为了 RPM 去扩大容器挂载。

## 第四次：RPM Release 里出现 '-'

错误：

```text
error: line 8: Illegal char '-' (0x2d) in:
Release:        0.1.rc6-g88cf2315c51c-g88cf2315c51c
```

两个独立问题叠在一起：

1. `CONFIG_LOCALVERSION_AUTO=y` 已经会追加 `-g<sha>`，workflow 又手动传了
   `LOCALVERSION="-g<sha>"`，所以出现两个 `-g<sha>`；
2. RPM 的 `Version`/`Release` 字段不允许 `-`，而脚本把 kernel release
   的后半段直接塞进 `Release`。

修复：

- workflow 改用 `LOCALVERSION="-liuqin-test"`，让 `setlocalversion` 只追加
  一次 commit；
- RPM 脚本只对 `Version`/`Release` 做字符替换：

```sh
rpm_base=$(printf '%s' "$base" | tr -c 'A-Za-z0-9._+~' '.')
rpm_extra=$(printf '%s' "$extra" | tr -c 'A-Za-z0-9._+~' '.')
```

- `Provides: kernel-uname-r`、`/usr/lib/modules/<release>` 和
  `/usr/share/liuqin/kernel.release` 继续使用**精确** kernel release，
  不改变模块匹配和 stage1 检查。

commit：

- `linux/liuqin-7.4-test`：`ed1530ea47bb`
- 集成仓：`ddcaba2`

## 第五次：Provides 里的 double separator

错误：

```text
Invalid version (double separator '-'):
Provides: kernel-uname-r = 7.4.0-rc6-liuqin-test-ged1530ea47bb
```

RPM 的 versioned dependency 只允许一个 `version-release` 分隔符；kernel
release 本身有多个 `-`，无法作为 `kernel-uname-r = <exact>` 的版本号。

修复：

- 不再生成 `Provides: kernel-uname-r = $release`；
- 精确 release 继续用于：
  - `/usr/lib/modules/<release>` 路径；
  - `/usr/share/liuqin/kernel.release`；
- `install` 动作需要 release 时，从 RPM 的文件列表读取：

```sh
rpm -qp --qf '[%{FILENAMES}\n]' "$rpm_file" |
    sed -n 's#^/usr/lib/modules/\([^/]*\)/.*#\1#p' | head -1
```

这样 RPM 的 `Version`/`Release` 只含合法字符，而模块路径和 stage1 检查仍
使用精确的 kernel release。

commit：`01bf363`（集成仓）。

## 第六次：checkout 过慢

linux tree 原来用：

```yaml
fetch-depth: 0
```

测试构建只需要当前 HEAD，完整 Linux 历史和 tags 没有用途。已改为：

```yaml
fetch-depth: 1
```

commit：`e21a39870427`（linux test 分支）。

同时：

- 关闭 `CONFIG_LOCALVERSION_AUTO`；
- 用显式的 `LOCALVERSION="-liuqin-test-g<sha>"` 保证 release 唯一；
- 避免 setlocalversion 再追加一次 `-g<sha>`。

这样 `fetch-depth: 1` 也不会让不同 test 构建共用同一个 release。

## 第七次：build-initramfs storage_mode 未定义

错误：

```text
build-initramfs.sh: 75: storage_mode: parameter not set
```

删除 stage 2 时，`root_profile` 和 `storage_mode` 的赋值被一起删掉了，
但 slot-success helper 的早期检查已经在 `set -u` 下读取它们。

修复：在 ROOTFS 检查之后、第一次使用之前恢复：

```sh
root_profile=${LIUQIN_ROOT_PROFILE:-fedora}
storage_mode=${LIUQIN_STORAGE_MODE:-readonly}
```

commit：`8418767`。

同一次修改还确认了：

- `telnetd -F` 是 BusyBox 支持的“前台运行”选项；
- 记录 `$!` 到 `/run/telnetd.pid`，switch_root 按 PID kill，不再依赖
  rootfs BusyBox；
- stage 2/Ubuntu 代码已彻底删除，`ROOTFS=none` 是唯一合法输入；
- UFS 等待超时可配置，默认为 30 秒。
