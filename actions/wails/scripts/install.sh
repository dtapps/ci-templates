#!/bin/sh
# 安装 wails v2 CLI：官方无预编译二进制，统一 go install
set -eu

PACKAGE='github.com/wailsapp/wails/v2/cmd/wails'
GO_MODULE='github.com/wailsapp/wails/v2'
BINARY='wails'
version="${VERSION:-latest}"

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
bin_dir="$(go env GOPATH)/bin"
exe=''
if [ "${RUNNER_OS:-}" = 'Windows' ]; then exe='.exe'; fi

echo "开始安装 ${BINARY} v2 CLI（go install）: $version"
go install "${PACKAGE}@${version}"

if [ -n "${GITHUB_PATH:-}" ]; then
  printf '%s\n' "$bin_dir" >>"$GITHUB_PATH"
fi
echo "获取到安装目录: $bin_dir"

path="$bin_dir/${BINARY}${exe}"
if [ ! -x "$path" ]; then
  echo "::error::${BINARY} 安装失败，未找到可执行文件: $path"
  exit 1
fi

raw="$("$path" version 2>/dev/null || "$path" -version 2>/dev/null || true)"
resolved="$(printf '%s' "$raw" | sed -n '/[^[:space:]]/p' | head -n 1)"
echo "获取到 ${BINARY} 路径: $path"
echo "获取到 ${BINARY} 版本: ${resolved:-未知}"
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "path=$path"
    echo "version=${resolved:-unknown}"
  } >>"$GITHUB_OUTPUT"
fi
