#!/bin/sh
# SPDX-License-Identifier: MIT
#
# 按 kernel/source.json 的当前来源下载一次内核 CI 产物。
#
# 两个内核仓库的产物结构相同，这里只决定从哪个仓库、分支和工作流取。
# 路径按来源分开，并在标准输出给出相对于本仓库的准确目录：
#
#   ci/<source>/liuqin-kernel-<commit>
#
# 没有可用产物时直接失败，不改用另一个来源。
set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
source_json=$project_root/kernel/source.json

die() { printf 'fetch-liuqin-kernel: %s\n' "$*" >&2; exit 1; }
say() { printf 'fetch-liuqin-kernel: %s\n' "$*" >&2; }

field() { # SOURCE FIELD
	python3 - "$source_json" "$1" "$2" <<'PY'
import json
import sys

config = json.load(open(sys.argv[1]))
source = config["default"] if sys.argv[2] == "default" else sys.argv[2]
values = {"source": source, **config["sources"][source]}
print(values[sys.argv[3]])
PY
}

source=$(field default source) || die "cannot read the default source from $source_json"
repo_url=$(field "$source" repo) || die "no source '$source' in $source_json"
branch=$(field "$source" branch) || die "no source '$source' in $source_json"
workflow=$(field "$source" workflow) || die "no source '$source' in $source_json"
case $source in
'' | .* | *[!A-Za-z0-9._-]*) die "unsafe source id: $source" ;;
esac
repo=${repo_url#https://github.com/}
repo=${repo%.git}
[ -n "$repo" ] && [ "$repo" != "$repo_url" ] || die "unsupported repo URL: $repo_url"
say "source:   $source"
say "repo:     $repo"
say "branch:   $branch"
say "workflow: $workflow"

command -v gh >/dev/null 2>&1 || die 'gh is required'
[ -n "${GH_TOKEN:-}" ] || gh auth status >/dev/null 2>&1 ||
	die 'GH_TOKEN is not set and gh is not authenticated'

# 成功的、非 PR 的 run 才可用于装配。通过 run 的提交名找与它同名的
# liuqin-kernel-<commit> artifact，选到后再按 run 下载。
selection=$(gh run list -R "$repo" --workflow "$workflow" \
	--branch "$branch" --status success --limit 10 \
	--json databaseId,headSha,event \
	--jq '.[] | select(.event != "pull_request") | "\(.databaseId) \(.headSha)"') ||
	die "cannot list $workflow runs in $repo"
run_id=
head_sha=
while read -r rid rsha; do
	[ -n "${rid:-}" ] || continue
	case $rsha in
	*[!0-9a-f]* | '') continue ;;
	esac
	if gh api "repos/$repo/actions/runs/$rid/artifacts" \
		--jq '.artifacts[].name' 2>/dev/null |
		grep -qxF "liuqin-kernel-$rsha"; then
		run_id=$rid
		head_sha=$rsha
		break
	fi
done <<EOF
$selection
EOF
[ -n "$run_id" ] && [ -n "$head_sha" ] ||
	die "no successful $workflow run with a liuqin-kernel artifact on $branch"

relative="ci/$source/liuqin-kernel-$head_sha"
destination=$project_root/$relative
mkdir -p "$project_root/ci/$source"
tmp=$(mktemp -d "$project_root/ci/$source/.fetch.XXXXXX")
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
say "run:      $run_id"
say "commit:   $head_sha"
gh run download "$run_id" -R "$repo" -n "liuqin-kernel-$head_sha" \
	-D "$tmp/liuqin-kernel-$head_sha" ||
	die "cannot download liuqin-kernel-$head_sha from run $run_id"
rm -rf "$destination"
mv "$tmp/liuqin-kernel-$head_sha" "$destination"
trap - EXIT HUP INT TERM
rm -rf "$tmp"
say "artifact: $relative"
printf '%s\n' "$relative"
