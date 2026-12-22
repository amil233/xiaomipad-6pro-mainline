#!/bin/sh
# SPDX-License-Identifier: MIT
#
# 设备侧的文件型载荷：固件、WLAN board 数据、ALSA UCM2 配置，以及少量
# 根文件系统策略（救援通道、Akonadi 自启动屏蔽）。打成一个 `liuqin-device`
# RPM 装进 Fedora 的根。
#
# 只放文件，不装服务：KDE Plasma Desktop 自带亮度、电源菜单和虚拟键盘。
# 这里的 user mask 只关闭不使用的 Akonadi 自动启动，不替代桌面组件。需要跑起来
# 的设备逻辑（MAC、蓝牙地址、传感器栈）在 `liuqin-sensors` /
# `device/fedora-overlay` 里。
#
# 在 fedora:45 容器里跑：
#   sh tools/fedora-container.sh 'sh tools/build-liuqin-device-rpm.sh build install'
#
#   build   出 RPM（只要仓库里的 device/ 输入）
#   install 装进树
#   check   检查树里的关键文件
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
out_dir=${OUT:-"$project_root/out/fedora-rpm"}
tree=${TREE:-"$project_root/tools/local/fedora-kde-mobile-45-arm64/rootfs"}
pkg_name=liuqin-device
version=1.0
stage_rel=/usr/lib/firmware
audio_topology=${AUDIO_TOPOLOGY:-}

die() { printf 'build-liuqin-device-rpm: %s\n' "$*" >&2; exit 1; }
say() { printf 'build-liuqin-device-rpm: %s\n' "$*"; }

usage() {
	cat <<'EOF'
usage: build-liuqin-device-rpm.sh build|install|check

  build    出 liuqin-device RPM（需要 rpmbuild）
  install  装进树（需要 rpm）
  check    检查树里的固件、WLAN board 和 UCM2 文件
EOF
}

need() { command -v "$1" >/dev/null 2>&1 || die "$1 is missing; run through tools/fedora-container.sh"; }

build_rpm() {
	need rpmbuild
	firmware=$project_root/device/firmware$stage_rel
	wlan=$project_root/device/wlan-tuple
	ucm=$project_root/device/ucm2
	[ -d "$firmware" ] || die "no firmware tree: $firmware"
	[ -f "$wlan/hw2.0/board-2.bin" ] || die "no WLAN tuple: $wlan"
	[ -f "$ucm/conf.d/sm8450/Xiaomi-Pad-6-Pro.conf" ] || die "no UCM2 config: $ucm"
	[ -n "$audio_topology" ] || die "set AUDIO_TOPOLOGY to the built AudioReach topology"
	[ -f "$audio_topology" ] || die "no AudioReach topology: $audio_topology"

	stage=$out_dir/stage
	# 只清自己这次的中间产物：OUT 目录里可能还有别的包。
	rm -rf "$out_dir/stage" "$out_dir/rpmbuild" "$out_dir/$pkg_name.spec"
	rm -f "$out_dir/$pkg_name-"*.aarch64.rpm
	mkdir -p "$stage/usr/lib/firmware/updates/ath11k/WCN6855/hw2.0" \
		"$stage/usr/lib/firmware/updates/ath11k/WCN6855/hw2.1" \
		"$stage/usr/lib/firmware/qcom/sm8450" \
		"$stage/usr/share/alsa/ucm2/conf.d/sm8450" \
		"$stage/usr/share/alsa/ucm2/Qualcomm/sm8450/Xiaomi-Pad-6-Pro"

	say 'staging firmware'
	cp -a "$firmware/." "$stage/usr/lib/firmware/"

	# The AudioReach topology is built from device/audio-topology/liuqin-speakers.m4.
	# It lives on the persistent root with the rest of the firmware: the card
	# probes long after switch_root, and the stage-1 initramfs is gone by then.
	say 'staging the AudioReach topology'
	install -m 0644 "$audio_topology" \
		"$stage/usr/lib/firmware/qcom/sm8450/Xiaomi-Pad-6-Pro-tplg.bin"

	say 'staging WLAN board data'
	for revision in hw2.0 hw2.1; do
		for file in "$wlan/$revision"/*; do
			[ -f "$file" ] || continue
			case $file in
			*/board-2.bin|*/amss.bin|*/m3.bin|*/regdb.bin) ;;
			*) continue ;;
			esac
			cp "$file" "$stage/usr/lib/firmware/updates/ath11k/WCN6855/$revision/"
		done
	done
	# hw2.1 里没有 regdb.bin，和 hw2.0 共用一份。
	[ -f "$stage/usr/lib/firmware/updates/ath11k/WCN6855/hw2.1/regdb.bin" ] ||
		cp "$stage/usr/lib/firmware/updates/ath11k/WCN6855/hw2.0/regdb.bin" \
			"$stage/usr/lib/firmware/updates/ath11k/WCN6855/hw2.1/regdb.bin"

	say 'staging the provisioning tool'
	# 出厂数据（WLAN/BT 地址、喇叭校准、SSC registry 与传感器校准）只能从
	# persist 读，刷完机又没有别的办法把文件送进平板：脚本随包进根目录，
	# 设备上直接 `sudo liuqin-provision`（= 仓库里的
	# tools/provision-liuqin-from-persist.sh），不用再从刷机主机拷贝。
	# -D：$stage/usr/local/sbin 要到下面“rescue channel”那一步才建，
	# 这里必须自己把上级目录带出来。
	install -D -m 0755 "$project_root/tools/provision-liuqin-from-persist.sh" \
		"$stage/usr/local/sbin/liuqin-provision"

	say 'staging the rescue channel'
	overlay=$project_root/device/fedora-overlay
	busybox=$project_root/tools/local/busybox-arm64/usr/bin/busybox
	[ -d "$overlay" ] || die "no overlay: $overlay"
	[ -x "$busybox" ] || die "no static busybox at $busybox (run tools/fetch-busybox-arm64.sh)"
	mkdir -p "$stage/usr/local/bin" "$stage/usr/local/sbin" "$stage/etc/systemd/system/multi-user.target.wants" \
		"$stage/etc/udev/rules.d"
	cp "$overlay/usr/local/bin/liuqin-shell" "$stage/usr/local/bin/"
	cp "$overlay/usr/local/sbin/liuqin-rescue" "$overlay/usr/local/sbin/liuqin-usb-rescue" "$stage/usr/local/sbin/"
	cp "$overlay/usr/local/sbin/liuqin-init" "$stage/usr/local/sbin/"
	cp "$busybox" "$stage/usr/local/bin/busybox"
	cp "$overlay/etc/systemd/system/liuqin-usb-rescue.service" "$stage/etc/systemd/system/"
	ln -sfn ../liuqin-usb-rescue.service \
		"$stage/etc/systemd/system/multi-user.target.wants/liuqin-usb-rescue.service"
	# Fedora 的 rmtfs.service 是给 Qualcomm 笔记本的 modem 供文件的；这台没有
	# modem，而且 fail-closed 的只读基线下它必然失败。drop-in 让它默认跳过。
	mkdir -p "$stage/etc/systemd/system/rmtfs.service.d"
	cp "$overlay/etc/systemd/system/rmtfs.service.d/10-liuqin.conf" \
		"$stage/etc/systemd/system/rmtfs.service.d/"
	# usb0 的地址由救援脚本管；NetworkManager 接管会把它换成自己 DHCP 拿到的
	# 租约地址，telnet 就再也连不上（监听还在，地址变了）。
	mkdir -p "$stage/etc/NetworkManager/conf.d"
	cp "$overlay/etc/NetworkManager/conf.d/99-liuqin-usb-rescue.conf" \
		"$stage/etc/NetworkManager/conf.d/"
	# Fedora 的 grub2 有个用户级单元每会话给 grubenv 打 boot_success；这台
	# 机器没有 GRUB，它会失败并在会话日志里留红字。drop-in 让它跳过。
	mkdir -p "$stage/etc/systemd/user/grub-boot-success.service.d"
	cp "$overlay/etc/systemd/user/grub-boot-success.service.d/10-liuqin.conf" \
		"$stage/etc/systemd/user/grub-boot-success.service.d/"
	# Akonadi only serves KDE PIM applications. Mask its control service and
	# kalendarac's generated autostart unit so a desktop session does not spawn
	# the crashing Akonadi stack; the package files stay installed.
	mkdir -p "$stage/etc/systemd/user"
	ln -sfn /dev/null "$stage/etc/systemd/user/akonadi_control.service"
	ln -sfn /dev/null \
		"$stage/etc/systemd/user/app-org.kde.kalendarac@autostart.service"
	cp "$overlay/etc/udev/rules.d/80-liuqin-fastrpc.rules" "$stage/etc/udev/rules.d/"
	mkdir -p "$stage/usr/lib/systemd/system-sleep"
	cp "$overlay/usr/local/sbin/liuqin-suspend-log" "$stage/usr/local/sbin/"
	cp "$overlay/usr/lib/systemd/system-sleep/50-liuqin-suspend-log" \
		"$stage/usr/lib/systemd/system-sleep/"
	mkdir -p "$stage/etc/modules-load.d"
	cp "$overlay/etc/modules-load.d/liuqin-audio.conf" "$stage/etc/modules-load.d/"
	mkdir -p "$stage/usr/share/pipewire/client.conf.d" \
		"$stage/usr/share/pipewire/pipewire-pulse.conf.d"
	cp "$overlay/usr/share/pipewire/client.conf.d/50-quad-upmix.conf" \
		"$stage/usr/share/pipewire/client.conf.d/"
	cp "$overlay/usr/share/pipewire/pipewire-pulse.conf.d/50-quad-upmix.conf" \
		"$stage/usr/share/pipewire/pipewire-pulse.conf.d/"
	chmod 0755 "$stage/usr/local/bin/liuqin-shell" "$stage/usr/local/bin/busybox" \
		"$stage/usr/local/sbin/liuqin-rescue" "$stage/usr/local/sbin/liuqin-usb-rescue" \
		"$stage/usr/local/sbin/liuqin-init" \
		"$stage/usr/local/sbin/liuqin-suspend-log"

	say 'staging UCM2'
	cp "$ucm/conf.d/sm8450/Xiaomi-Pad-6-Pro.conf" "$stage/usr/share/alsa/ucm2/conf.d/sm8450/"
	cp "$ucm/Qualcomm/sm8450/Xiaomi-Pad-6-Pro/HiFi.conf" \
		"$stage/usr/share/alsa/ucm2/Qualcomm/sm8450/Xiaomi-Pad-6-Pro/"
	cp "$ucm/Qualcomm/sm8450/Xiaomi-Pad-6-Pro/HiFi-Quad.conf" \
		"$stage/usr/share/alsa/ucm2/Qualcomm/sm8450/Xiaomi-Pad-6-Pro/"

	spec=$out_dir/$pkg_name.spec
	cat >"$spec" <<EOF
%define debug_package %{nil}
%define __strip /bin/true
%define _build_id_links none

Name:           $pkg_name
Version:        $version
Release:        1
Summary:        Xiaomi Pad 6 Pro (liuqin) firmware, board data and rootfs policy
License:        Proprietary and MIT
BuildArch:      aarch64
AutoReqProv:    no
%description
Firmware, the WLAN board data, ALSA UCM2 configuration and small rootfs policy
files for the Xiaomi Pad 6 Pro (liuqin).  Files only: no services.
%install
mkdir -p %{buildroot}
cp -a $stage/. %{buildroot}/
%files
/etc/udev/rules.d/80-liuqin-fastrpc.rules
/etc/modules-load.d/liuqin-audio.conf
/usr/lib/firmware
/usr/share/alsa/ucm2
/usr/local/bin/busybox
/usr/local/bin/liuqin-shell
/usr/local/sbin/liuqin-provision
/usr/local/sbin/liuqin-rescue
/usr/local/sbin/liuqin-usb-rescue
/usr/local/sbin/liuqin-init
/usr/local/sbin/liuqin-suspend-log
/usr/lib/systemd/system-sleep/50-liuqin-suspend-log
/etc/systemd/system/liuqin-usb-rescue.service
/etc/systemd/system/multi-user.target.wants/liuqin-usb-rescue.service
/etc/systemd/system/rmtfs.service.d/10-liuqin.conf
/etc/NetworkManager/conf.d/99-liuqin-usb-rescue.conf
/etc/systemd/user/grub-boot-success.service.d/10-liuqin.conf
/etc/systemd/user/akonadi_control.service
/etc/systemd/user/app-org.kde.kalendarac@autostart.service
/usr/share/pipewire/client.conf.d/50-quad-upmix.conf
/usr/share/pipewire/pipewire-pulse.conf.d/50-quad-upmix.conf
EOF

	say "building $pkg_name-$version-1.aarch64.rpm"
	rpmbuild -bb --quiet --define "_topdir $out_dir/rpmbuild" "$spec" \
		>"$out_dir/rpmbuild.log" 2>&1 || { tail -40 "$out_dir/rpmbuild.log" >&2; die 'rpmbuild failed'; }
	mv "$out_dir/rpmbuild/RPMS/aarch64/$pkg_name-$version-1.aarch64.rpm" "$out_dir/" ||
		die 'rpmbuild produced no RPM'
	rm -rf "$out_dir/stage" "$out_dir/rpmbuild" "$out_dir/$pkg_name.spec"
	say "rpm: $out_dir/$pkg_name-$version-1.aarch64.rpm"
}

# Fedora 的 linux-firmware 用 install-xz 安装，树里是 .xz 而不是原文件名；
# 内核的 FW_LOADER_COMPRESS_XZ 会自己解。断言时要认这几种后缀。
tree_firmware_present() { # 树内绝对路径（不带压缩后缀）
	for suffix in '' .xz .zst; do
		[ -f "$tree$1$suffix" ] && return 0
	done
	return 1
}

ensure_cirrus_dsp_firmware() {
	# 四个喇叭的 DSP 固件属于 Fedora 的 linux-firmware，但按厂商拆成了
	# cirrus-audio-firmware 子包；KDE Edition 的包集不保证装上它。缺了它
	# cs35l41 不会 probe，音频这条链在刷机后才断。
	cirrus_missing=
	for firmware_name in cs35l41-dsp1-spk-prot.wmfw cs35l41-dsp1-spk-prot.bin; do
		tree_firmware_present "/usr/lib/firmware/cirrus/$firmware_name" || cirrus_missing=1
	done
	[ -z "$cirrus_missing" ] && return 0
	say 'the tree has no CS35L41 DSP firmware; fetching cirrus-audio-firmware'
	command -v dnf >/dev/null 2>&1 ||
		die 'dnf is needed to fetch cirrus-audio-firmware; run through tools/fedora-container.sh'
	mkdir -p "$out_dir/tree-rpms"
	rm -f "$out_dir"/tree-rpms/*.rpm
	dnf -y download --destdir="$out_dir/tree-rpms" cirrus-audio-firmware \
		>"$out_dir/tree-dnf.log" 2>&1 ||
		{ tail -30 "$out_dir/tree-dnf.log" >&2; die 'dnf could not download cirrus-audio-firmware'; }
	rpm --root "$tree" -U --noscripts --nosignature --nodeps --replacefiles \
		"$out_dir"/tree-rpms/*.rpm >"$out_dir/tree-rpm.log" 2>&1 ||
		{ tail -30 "$out_dir/tree-rpm.log" >&2; die 'rpm could not install cirrus-audio-firmware'; }
	say 'installed into the tree: cirrus-audio-firmware'
}

install_into_tree() {
	need rpm
	[ -d "$tree" ] || die "no Fedora tree at $tree"
	# shellcheck disable=SC2012
	rpm_file=$(ls -t "$out_dir"/$pkg_name-*.aarch64.rpm 2>/dev/null | head -1)
	[ -n "$rpm_file" ] || die "no RPM in $out_dir; run the build action first"
	ensure_cirrus_dsp_firmware
	say "installing $rpm_file"
	rpm --root "$tree" -U --replacepkgs --noscripts --nosignature --nodeps "$rpm_file" ||
		die 'rpm could not install the package'
	check_tree
}

check_tree() {
	[ -d "$tree" ] || die "no Fedora tree at $tree"
	for path in \
		/usr/local/sbin/liuqin-rescue \
		/usr/local/sbin/liuqin-init \
		/usr/local/sbin/liuqin-provision \
		/usr/local/bin/busybox \
		/etc/modules-load.d/liuqin-audio.conf \
		/etc/systemd/system/multi-user.target.wants/liuqin-usb-rescue.service \
		/etc/systemd/system/rmtfs.service.d/10-liuqin.conf \
		/etc/NetworkManager/conf.d/99-liuqin-usb-rescue.conf \
		/etc/systemd/user/grub-boot-success.service.d/10-liuqin.conf \
		/usr/lib/firmware/updates/ath11k/WCN6855/hw2.0/board-2.bin \
		/usr/lib/firmware/updates/ath11k/WCN6855/hw2.1/board-2.bin \
		/usr/lib/firmware/novatek/liuqin/novatek_nt36532_m81_fw_tm.bin \
		/usr/lib/firmware/novatek/liuqin/novatek_nt36532_m81_fw_csot.bin \
		/usr/lib/firmware/cirrus/cs35l41-dsp1-spk-prot.wmfw \
		/usr/lib/firmware/cirrus/cs35l41-dsp1-spk-prot.bin \
		/usr/lib/firmware/qcom/sm8450/Xiaomi-Pad-6-Pro-tplg.bin \
		/usr/lib/firmware/updates/qcom/vpu/vpu20_4v.mbn \
		/usr/share/alsa/ucm2/conf.d/sm8450/Xiaomi-Pad-6-Pro.conf \
		/usr/share/alsa/ucm2/Qualcomm/sm8450/Xiaomi-Pad-6-Pro/HiFi.conf; do
		tree_firmware_present "$path" || die "missing in the tree: $path"
	done
	for path in \
		/etc/systemd/user/akonadi_control.service \
		/etc/systemd/user/app-org.kde.kalendarac@autostart.service; do
		[ -L "$tree$path" ] && [ "$(readlink "$tree$path")" = /dev/null ] ||
			die "not masked in the tree: $path"
	done
	say "firmware files: $(find "$tree/usr/lib/firmware" -type f | wc -l | tr -d ' ')"
	say "package: $(rpm --root "$tree" -q $pkg_name 2>/dev/null || echo 'not installed')"
}

case ${1:-} in
build) build_rpm ;;
install) install_into_tree ;;
check) check_tree ;;
-h | --help) usage; exit 0 ;;
'') usage; exit 1 ;;
*) die "unknown action: $1 (see --help)" ;;
esac
