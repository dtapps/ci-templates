#!/bin/sh
# 安装 wails3 CLI：官方 Release 不带二进制资产，统一源码编译
set -eu
. "$(dirname "$0")/common.sh"

GO_MODULE='github.com/wailsapp/wails/v3'
version="${VERSION:-}"

if [ -n "${GO_VERSION_FILE:-}" ]; then
  if [ -f "$GO_VERSION_FILE" ]; then
    mod_version="$(go list -m -modfile="$GO_VERSION_FILE" -f '{{.Version}}' "$GO_MODULE" 2>/dev/null || true)"
    case "$mod_version" in
      v[0-9]*)
        version="$mod_version"
        echo "从 $GO_VERSION_FILE 读取到 $GO_MODULE 版本: $version"
        ;;
      *)
        echo "::warning::$GO_VERSION_FILE 中未找到 $GO_MODULE 的有效版本，回退 version: $version"
        ;;
    esac
  else
    echo "::warning::go-version-file 不存在: $GO_VERSION_FILE，回退 version: $version"
  fi
fi

bin_dir="$(go_bin_dir)"
exe="$(exe_suffix)"
target="${version:-latest}"

echo "开始安装 wails3 CLI（go install）: $target"
go install "github.com/wailsapp/wails/v3/cmd/wails3@$target"

export_path "$bin_dir"

path="$bin_dir/wails3$exe"
if [ ! -x "$path" ]; then
  echo "::error::wails3 安装失败，未找到可执行文件: $path"
  exit 1
fi

raw="$("$path" version 2>/dev/null || "$path" -version 2>/dev/null || true)"
# 取第一行非空内容，避免输出首行为空导致显示「未知」
resolved="$(printf '%s' "$raw" | sed -n '/[^[:space:]]/p' | head -n 1)"
echo "获取到 wails3 路径: $path"
echo "获取到 wails3 版本: ${resolved:-未知}"
write_output path "$path"
write_output version "${resolved:-unknown}"
