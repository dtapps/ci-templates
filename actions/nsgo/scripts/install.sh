#!/bin/sh
# 安装 nsgo CLI：默认下载官方 Release 二进制，下载失败或指定 go-install 时源码编译
set -eu

REPO='nsgo-dev/nsgo'
PACKAGE='github.com/nsgo-dev/nsgo/cmd/nsgo'
GO_MODULE='github.com/nsgo-dev/nsgo'
BINARY='nsgo'
mode="${INSTALL_MODE:-binary}"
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
installed=0

if [ "$mode" = 'binary' ]; then
  case "${RUNNER_OS:-}/${RUNNER_ARCH:-}" in
    Linux/X64)
      os='linux'
      arch='amd64'
      ;;
    Linux/ARM64)
      os='linux'
      arch='arm64'
      ;;
    macOS/X64)
      os='darwin'
      arch='amd64'
      ;;
    macOS/ARM64)
      os='darwin'
      arch='arm64'
      ;;
    Windows/X64)
      os='windows'
      arch='amd64'
      ;;
    Windows/ARM64)
      os='windows'
      arch='arm64'
      ;;
    *)
      echo "::error::不支持的平台: ${RUNNER_OS:-}/${RUNNER_ARCH:-}"
      exit 1
      ;;
  esac
  ext='tar.gz'
  if [ "$os" = 'windows' ]; then ext='zip'; fi

  if [ "$version" = 'latest' ]; then
    # nsgo 目前只有 nightly 预发布，/releases/latest 取不到，改用 releases 列表第一条
    tag="$(curl -fsSL --retry 3 "https://api.github.com/repos/${REPO}/releases?per_page=1" \
      | grep -m1 '"tag_name"' | sed -E 's/.*"tag_name": *"([^"]+)".*/\1/' || true)"
  else
    case "$version" in
      v*) tag="$version" ;;
      *) tag="v$version" ;;
    esac
  fi

  if [ -n "$tag" ]; then
    # 资产名里的版本不带 v 前缀
    asset="${BINARY}_${tag#v}_${os}_${arch}.${ext}"
    url="https://github.com/${REPO}/releases/download/${tag}/${asset}"
    echo "开始下载 ${BINARY}: $url"
    tmp="$(mktemp -d)"
    archive="$tmp/${BINARY}.${ext}"
    if curl -fsSL --retry 3 -o "$archive" "$url"; then
      case "$ext" in
        zip)
          if command -v unzip >/dev/null 2>&1; then
            unzip -oq "$archive" -d "$tmp"
          else
            tar -xf "$archive" -C "$tmp"
          fi
          ;;
        tar.gz) tar -xzf "$archive" -C "$tmp" ;;
      esac
      src="$tmp/${BINARY}${exe}"
      if [ ! -f "$src" ]; then
        src="$(find "$tmp" -type f -name "${BINARY}*" | head -n 1)"
      fi
      if [ -n "$src" ] && [ -f "$src" ]; then
        mkdir -p "$bin_dir"
        mv "$src" "$bin_dir/${BINARY}${exe}"
        chmod +x "$bin_dir/${BINARY}${exe}"
        installed=1
      fi
    fi
  fi
  if [ "$installed" = 0 ]; then
    echo "::warning::${BINARY} 二进制不可用，回退 go install"
  fi
fi

if [ "$installed" = 0 ]; then
  echo "开始安装 ${BINARY} CLI（go install）: $version"
  go install "${PACKAGE}@${version}"
fi

if [ -n "${GITHUB_PATH:-}" ]; then
  printf '%s\n' "$bin_dir" >>"$GITHUB_PATH"
fi
echo "获取到安装目录: $bin_dir"

path="$bin_dir/${BINARY}${exe}"
if [ ! -x "$path" ]; then
  echo "::error::${BINARY} 安装失败，未找到可执行文件: $path"
  exit 1
fi

raw="$("$path" version 2>/dev/null || "$path" --version 2>/dev/null || true)"
resolved="$(printf '%s' "$raw" | sed -n '/[^[:space:]]/p' | head -n 1)"
echo "获取到 ${BINARY} 路径: $path"
echo "获取到 ${BINARY} 版本: ${resolved:-未知}"
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "path=$path"
    echo "version=${resolved:-unknown}"
  } >>"$GITHUB_OUTPUT"
fi
