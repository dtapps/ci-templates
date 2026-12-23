#!/bin/sh
# 安装 fnpack：按平台下载官方二进制，装到 ~/.local/bin 并导出到 PATH
set -eu
. "$(dirname "$0")/common.sh"

version="${VERSION:-1.3.4}"
plat="$(pkg_platform)"
exe="$(exe_suffix)"
dir="$(install_dir)"
url="https://static2.fnnas.com/fnpack/fnpack-${version}-${plat}"

echo "开始下载 fnpack: $url"
tmp="$(mktemp -d)"
fetch "$url" "$tmp/fnpack"
place_binary "$tmp/fnpack" "$dir/fnpack$exe"

export_path "$dir"

path="$dir/fnpack$exe"
if ! "$path" --help >/dev/null 2>&1; then
  echo "::error::fnpack 无法执行: $path（该平台包不兼容，或被系统安全检查拦截）"
  exit 1
fi
echo "获取到 fnpack 路径: $path"
echo "获取到 fnpack 版本: $version"
write_output path "$path"
write_output version "$version"
