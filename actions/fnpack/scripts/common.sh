#!/bin/sh
# 公共函数：平台映射、下载、安装与输出
set -eu

# 官方包命名的平台标识，如 linux-amd64 / darwin-arm64
pkg_platform() {
  case "${RUNNER_OS:-}/${RUNNER_ARCH:-}" in
    Linux/X64) printf 'linux-amd64' ;;
    Linux/ARM64 | Linux/ARM) printf 'linux-arm' ;;
    macOS/X64) printf 'darwin-amd64' ;;
    macOS/ARM64) printf 'darwin-arm64' ;;
    Windows/X64) printf 'windows-amd64' ;;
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

# fnpack 不依赖 Go，统一装到用户级 bin 目录
install_dir() {
  printf '%s/.local/bin' "$HOME"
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

# 移动到安装目录并加执行权限
place_binary() {
  src="$1"
  dest="$2"
  mkdir -p "$(dirname "$dest")"
  mv "$src" "$dest"
  chmod +x "$dest"
  echo "获取到可执行文件: $dest"
}
