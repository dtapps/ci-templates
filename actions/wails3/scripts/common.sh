#!/bin/sh
# 公共函数：平台映射、下载、解包、安装与输出
set -eu

# 发布包命名的平台标识，如 linux-amd64 / darwin-arm64 / windows-386
pkg_platform() {
  case "${RUNNER_OS:-}/${RUNNER_ARCH:-}" in
    Linux/X64) printf 'linux-amd64' ;;
    Linux/ARM64) printf 'linux-arm64' ;;
    Linux/ARM) printf 'linux-arm' ;;
    Linux/X86) printf 'linux-386' ;;
    macOS/X64) printf 'darwin-amd64' ;;
    macOS/ARM64) printf 'darwin-arm64' ;;
    Windows/X64) printf 'windows-amd64' ;;
    Windows/ARM64) printf 'windows-arm64' ;;
    Windows/X86) printf 'windows-386' ;;
    *)
      echo "::error::不支持的平台: ${RUNNER_OS:-}/${RUNNER_ARCH:-}" >&2
      return 1
      ;;
  esac
}

# Windows 下的可执行文件后缀
exe_suffix() {
  if [ "${RUNNER_OS:-}" = "Windows" ]; then
    printf '.exe'
  fi
}

# Go 安装目录，二进制统一放这里
go_bin_dir() {
  printf '%s/bin' "$(go env GOPATH)"
}

# 追加到 PATH，供后续步骤使用
export_path() {
  if [ -n "${GITHUB_PATH:-}" ]; then
    printf '%s\n' "$1" >>"$GITHUB_PATH"
  fi
  echo "获取到安装目录: $1"
}

# 写入步骤输出
write_output() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"
  fi
}

# 下载到指定路径
fetch() {
  curl -fsSL --retry 3 -o "$2" "$1"
}

# 解压；不是压缩包时按裸二进制原样复制
unpack() {
  archive="$1"
  dir="$2"
  case "$archive" in
    *.zip)
      if command -v unzip >/dev/null 2>&1; then
        unzip -oq "$archive" -d "$dir"
      elif [ "${RUNNER_OS:-}" = "Windows" ] && [ -x /c/Windows/System32/tar.exe ]; then
        # Windows 的 Git Bash 自带 GNU tar 不支持 zip，改用系统自带的 bsdtar
        /c/Windows/System32/tar.exe -xf "$archive" -C "$dir"
      else
        tar -xf "$archive" -C "$dir"
      fi
      ;;
    *.tar.gz | *.tgz)
      tar -xzf "$archive" -C "$dir"
      ;;
    *)
      cp "$archive" "$dir/$(basename "$archive")"
      ;;
  esac
}

# 在解压目录里找可执行文件，优先根目录同名文件
pick_binary() {
  dir="$1"
  name="$2"
  if [ -f "$dir/$name" ]; then
    printf '%s' "$dir/$name"
    return 0
  fi
  found="$(find "$dir" -type f -name "$name*" | head -n 1)"
  if [ -n "$found" ]; then
    printf '%s' "$found"
    return 0
  fi
  return 1
}

# 移动到安装目录并加执行权限
place_binary() {
  src="$1"
  dest="$2"
  mkdir -p "$(dirname "$dest")"
  mv "$src" "$dest"
  chmod +x "$dest"
  echo "获取到可执行文件: $dest"
}
