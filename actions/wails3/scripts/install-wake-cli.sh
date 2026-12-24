#!/bin/sh
# 安装 wails3-wake-cli：binary 下载官方预编译包，go-install 源码编译，none 跳过
set -eu
. "$(dirname "$0")/common.sh"

GO_MODULE='cnb.cool/dtapp/wails3-wake'
mode="${INSTALL_MODE:-binary}"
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

case "$mode" in
  binary)
    plat="$(pkg_platform)"
    ext='zip'
    case "$plat" in
      linux-*) ext='tar.gz' ;;
    esac
    if [ -n "$version" ] && [ "$version" != 'latest' ]; then
      case "$version" in
        v*) tag="$version" ;;
        *) tag="v$version" ;;
      esac
    else
      # 最新版本从 releases/latest 的重定向地址里取 tag
      tag="$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' 'https://cnb.cool/dtapp/wails3-wake/-/releases/latest')"
      tag="${tag##*/}"
    fi
    if [ -z "$tag" ]; then
      echo "::error::无法解析 wails3-wake-cli 最新版本，请用 wake-cli-version 指定"
      exit 1
    fi
    raw="${tag#v}"
    url="https://cnb.cool/dtapp/wails3-wake/-/releases/download/${tag}/wails3-wake-cli-${raw}-${plat}.${ext}"
    echo "开始下载 wails3-wake-cli: $url"
    tmp="$(mktemp -d)"
    archive="$tmp/pkg.$ext"
    fetch "$url" "$archive"
    unpack "$archive" "$tmp"
    src="$(pick_binary "$tmp" 'wails3-wake-cli')"
    place_binary "$src" "$bin_dir/wails3-wake-cli$exe"
    resolved="$tag"
    ;;
  go-install)
    target="${version:-latest}"
    echo "开始安装 wails3-wake-cli（go install）: $target"
    go install "cnb.cool/dtapp/wails3-wake/cmd/wails3-wake-cli@$target"
    resolved="$target"
    ;;
  none)
    echo "wake-cli 安装方式为 none，跳过"
    exit 0
    ;;
  *)
    echo "::error::不支持的 wake-cli 安装方式: $mode（可用 binary / go-install / none）"
    exit 2
    ;;
esac

export_path "$bin_dir"

path="$bin_dir/wails3-wake-cli$exe"
if [ ! -x "$path" ]; then
  echo "::error::wails3-wake-cli 安装失败，未找到可执行文件: $path"
  exit 1
fi
echo "获取到 wails3-wake-cli 路径: $path"
echo "获取到 wails3-wake-cli 版本: $resolved"
write_output path "$path"
write_output version "$resolved"
