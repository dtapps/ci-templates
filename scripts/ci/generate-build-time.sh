#!/bin/sh
# 构建时间（BUILD_TIME）文件生成脚本（跨仓库通用，复制本文件到 scripts/ci/ 即可）。
#
# 只负责把构建时间写成产物目录下的 BUILD_TIME 文件（纯文本单行）。
# 不算哈希、不碰 SHA256SUMS；不需要这份元数据时整步跳过即可。
#
# 用法：
#   BUILD_TIME=... sh scripts/ci/generate-build-time.sh [目录]     # 目录默认 .
#   sh scripts/ci/generate-build-time.sh --value '2026-01-01T00:00:00Z' dist
#
# 选项：
#   -v, --value VALUE  构建时间（缺省取环境变量 BUILD_TIME）
#   -h, --help         显示帮助
#
# 环境变量：BUILD_TIME、ARTIFACT_DIR（等价于位置参数，位置参数优先）。
#
# ⚠️ 本文件必须保持 POSIX sh 语法：CNB 的 stage 默认用 sh（dash/ash）。
#    不要引入 [[ ]]、数组、BASH_SOURCE 等 bash 专有写法。

set -eu

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: sh generate-build-time.sh [options] [DIR]

  -v, --value VALUE  构建时间（缺省取 BUILD_TIME 环境变量）
  -h, --help         显示帮助

DIR 默认为 .（也可用 ARTIFACT_DIR）。
EOF
}

DIR="${ARTIFACT_DIR:-.}"
VALUE=${BUILD_TIME:-}
POSITIONAL=''

while [ $# -gt 0 ]; do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    -v | --value)
      [ $# -ge 2 ] || die "--value 缺少参数"
      VALUE=$2
      shift 2
      ;;
    --)
      shift
      while [ $# -gt 0 ]; do
        [ -z "$POSITIONAL" ] || die "只允许指定一个目录"
        POSITIONAL=$1
        shift
      done
      ;;
    -*)
      die "未知选项：$1（用 --help 查看用法）"
      ;;
    *)
      [ -z "$POSITIONAL" ] || die "只允许指定一个目录"
      POSITIONAL=$1
      shift
      ;;
  esac
done

[ -z "$POSITIONAL" ] || DIR=$POSITIONAL
[ -n "$VALUE" ] || die '缺少构建时间：传 --value 或设置 BUILD_TIME 环境变量'
[ -d "$DIR" ] || die "目录不存在：$DIR"

printf '%s\n' "$VALUE" >"$DIR/BUILD_TIME"
printf '==> 已生成 %s/BUILD_TIME\n' "$DIR"
