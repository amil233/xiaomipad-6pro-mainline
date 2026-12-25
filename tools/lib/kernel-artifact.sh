#!/bin/sh
# SPDX-License-Identifier: MIT
#
# Check an explicitly selected kernel CI artifact, without storing its commit
# anywhere.
#
# A CI artifact is a directory named liuqin-kernel-<commit> whose
# kernel/build-info.json records the same commit.  That agreement is the
# consistency check; nothing in the repository pre-records a commit.
#
# Source this file, then call:
#   resolve_kernel_artifact ARTIFACT_OR_KERNEL_DIR
# It sets ARTIFACT, KERNEL_DIR, MODULES_DIR and KERNEL_COMMIT and returns 1 when
# the selected artifact is not consistent.  The caller prints its own message.
# There is deliberately no implicit "newest directory" fallback: the caller
# passes the exact directory selected for this build.

resolve_kernel_artifact() {
	_resolve_requested=${1:-}
	[ -n "$_resolve_requested" ] || return 1
	if [ -d "$_resolve_requested/kernel" ] && [ ! -f "$_resolve_requested/build-info.json" ]; then
		ARTIFACT=$(CDPATH= cd -- "$_resolve_requested" && pwd) || return 1
	else
		KERNEL_DIR=$(CDPATH= cd -- "$_resolve_requested" 2>/dev/null && pwd) || return 1
		ARTIFACT=$(dirname "$KERNEL_DIR")
	fi
	KERNEL_DIR=$ARTIFACT/kernel
	MODULES_DIR=$ARTIFACT/kernel-modules
	[ -f "$KERNEL_DIR/build-info.json" ] || return 1
	KERNEL_COMMIT=$(python3 -c \
		'import json, sys; print(json.load(open(sys.argv[1]))["commit"])' \
		"$KERNEL_DIR/build-info.json" 2>/dev/null) || return 1
	case $KERNEL_COMMIT in
	*[!0-9a-f]*) return 1 ;;
	'') return 1 ;;
	esac
	[ "$(basename "$ARTIFACT")" = "liuqin-kernel-$KERNEL_COMMIT" ] || return 1
	return 0
}
