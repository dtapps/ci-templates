#!/bin/sh
# GoReleaser 不能按 GOOS/GOARCH 过滤 archives，这里从完整配置派生「单平台」配置。
#
# 背景：Wails v3 的 GUI 构建依赖 CGO，CI 按系统拆 job，每个 job 只产出本平台的 bin/。
#       完整配置里有 6 条 meta 归档，直接跑会因为其它平台的 bin/ 不存在而报错，
#       所以先用本脚本裁出本机需要的那一条。
#
# 用法：
#   sh scripts/wails3-config.sh <os> <arch> <输出配置> [源配置]
#   sh scripts/wails3-config.sh linux amd64 .goreleaser.local.yaml
#   sh scripts/wails3-config.sh darwin arm64 out.yaml .goreleaser.yaml
#
# 裁剪规则：只按 archives 条目的 id 后缀识别，不解析 YAML。
#   条目首行是 `- id: <APP>-<os>-<arch>`；后缀匹配目标平台的整条保留，其余整条丢弃。
#   条目之外的内容（version / builds / before / checksum 等）原样保留。
#   因此模板里每条 archives 的 id 必须带 `<os>-<arch>` 后缀，且条目之间不要写注释。
#
# 参数：
#   os     linux | darwin | windows
#   arch   amd64 | arm64
#   输出配置  生成路径，通常放在仓库里并加进 .gitignore（如 .goreleaser.local.yaml）
#   源配置    默认 .goreleaser.yaml
#
# 退出码：0 成功；1 源配置读不了 / 没有匹配条目 / 匹配到多条；2 用法或参数错误。
#
# ⚠️ 本文件必须保持 POSIX sh 语法：CNB 的 stage 默认用 sh（dash/ash）。

set -eu

die() {
  printf '错误：%s\n' "$*" >&2
  exit 2
}

usage() {
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
}

case "${1:-}" in
  -h | --help)
    usage
    exit 0
    ;;
esac

if [ "$#" -lt 3 ] || [ "$#" -gt 4 ]; then
  die "用法：sh $0 <linux|darwin|windows> <amd64|arm64> <输出配置> [源配置]（--help 查看完整说明）"
fi

os=$1
arch=$2
output=$3
config=${4:-.goreleaser.yaml}

case "$os" in
  linux | darwin | windows) ;;
  *) die "不支持的 OS：${os}（只能是 linux / darwin / windows）" ;;
esac
case "$arch" in
  amd64 | arm64) ;;
  *) die "不支持的 Arch：${arch}（只能是 amd64 / arm64）" ;;
esac

[ -r "$config" ] || die "无法读取 GoReleaser 配置：${config}"

out_dir=$(dirname -- "$output")
[ -d "$out_dir" ] || die "输出目录不存在：${out_dir}"

tmp_output=$(mktemp "$out_dir/.wails3-config.XXXXXX")
trap 'rm -f "$tmp_output"' 0 1 2 15

awk -v os="$os" -v arch="$arch" '
  function trim(value) {
    sub(/^[[:space:]]+/, "", value)
    sub(/[[:space:]]+$/, "", value)
    return value
  }
  function indent_of(value) {
    match(value, /^[[:space:]]*/)
    return RLENGTH
  }
  function fail(message) {
    printf "[wails3-config] %s\n", message > "/dev/stderr"
    failed = 1
    exit 1
  }
  # 连续空行只留一个；文件末尾的空行不输出（裁掉条目后很容易留下一串）
  function put(line) {
    if (line ~ /^[[:space:]]*$/) {
      pending = 1
      return
    }
    if (pending) {
      print ""
      pending = 0
    }
    print line
  }
  function item_id(line,    value) {
    value = line
    sub(/^[[:space:]]*-[[:space:]]*id:[[:space:]]*/, "", value)
    value = trim(value)
    if (value ~ /^".*"$/ || value ~ /^\047.*\047$/) value = substr(value, 2, length(value) - 2)
    return value
  }
  BEGIN {
    in_archives = 0
    in_item = 0
    keep = 0
    list_indent = -1
    pending = 0
    matched = 0
    dropped = 0
    seen = ""
    suffix = "-" os "-" arch
  }
  {
    line = $0

    # 顶层键：切段，只有 archives 段需要裁剪
    if (line ~ /^[^[:space:]#]/) {
      in_item = 0
      keep = 0
      list_indent = -1
      key = line
      sub(/:.*/, "", key)
      key = trim(key)
      in_archives = (key == "archives")
      if (in_archives) archives_seen = 1
      put(line)
      next
    }

    if (!in_archives) {
      put(line)
      next
    }

    if (line ~ /^[[:space:]]*$/) {
      if (!in_item || keep) put(line)
      next
    }

    indent = indent_of(line)
    is_item = (line ~ /^[[:space:]]*-([[:space:]]|$)/)
    if (is_item && list_indent < 0) list_indent = indent

    # 条目首行：按 id 后缀决定整条留还是丢
    if (is_item && indent == list_indent) {
      if (line !~ /^[[:space:]]*-[[:space:]]*id:[[:space:]]*[^[:space:]]/) {
        fail("archives 条目首行必须是 - id: <APP>-<os>-<arch>（第 " NR " 行）")
      }
      id = item_id(line)
      keep = (length(id) > length(suffix) && substr(id, length(id) - length(suffix) + 1) == suffix)
      in_item = 1
      if (keep) {
        matched++
      } else {
        dropped++
      }
      seen = seen (seen == "" ? "" : " ") id
      if (keep) put(line)
      next
    }

    if (in_item) {
      if (keep) put(line)
      next
    }

    put(line)
  }
  END {
    if (failed) exit 1
    if (!archives_seen) {
      printf "[wails3-config] 配置里没有顶层 archives 段\n" > "/dev/stderr"
      exit 1
    }
    if (matched == 0) {
      printf "[wails3-config] 没有 id 以 %s 结尾的归档条目；现有条目：%s\n", suffix, seen > "/dev/stderr"
      exit 1
    }
    if (matched > 1) {
      printf "[wails3-config] 有 %d 条归档都匹配 %s，无法确定用哪一条\n", matched, suffix > "/dev/stderr"
      exit 1
    }
    if (dropped > 0) {
      printf "[wails3-config] 已裁剪 %d 个其它平台条目，保留 %s\n", dropped, suffix > "/dev/stderr"
    }
  }
' "$config" >"$tmp_output" || {
  rm -f "$tmp_output"
  exit 1
}

[ -s "$tmp_output" ] || {
  rm -f "$tmp_output"
  die "裁剪后配置为空"
}

mv "$tmp_output" "$output"
trap - 0 1 2 15
printf '==> 已生成 %s（平台 %s-%s）\n' "$output" "$os" "$arch"
