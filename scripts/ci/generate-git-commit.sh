#!/bin/sh
# 提交号（GIT_COMMIT）文件生成脚本（跨仓库通用，复制本文件到 scripts/ci/ 即可）。
#
# 只负责把提交号写成产物目录下的 GIT_COMMIT 文件（纯文本单行）。
# 不算哈希、不碰 SHA256SUMS；不需要这份元数据时整步跳过即可。
#
# 用法：
#   GIT_COMMIT=... sh scripts/ci/generate-git-commit.sh [目录]     # 目录默认 .
#   sh scripts/ci/generate-git-commit.sh --value abc1234 dist
#
# 选项：
#   -v, --value VALUE  提交号（缺省取环境变量 GIT_COMMIT）
#   -h, --help         显示帮助
#
# 环境变量：GIT_COMMIT、ARTIFACT_DIR（等价于位置参数，位置参数优先）。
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
Usage: sh generate-git-commit.sh [options] [DIR]

  -v, --value VALUE  提交号（缺省取 GIT_COMMIT 环境变量）
  -h, --help         显示帮助

DIR 默认为 .（也可用 ARTIFACT_DIR）。
EOF
}

DIR="${ARTIFACT_DIR:-.}"
VALUE=${GIT_COMMIT:-}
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
[ -n "$VALUE" ] || die '缺少提交号：传 --value 或设置 GIT_COMMIT 环境变量'
[ -d "$DIR" ] || die "目录不存在：$DIR"

printf '%s\n' "$VALUE" >"$DIR/GIT_COMMIT"
printf '==> 已生成 %s/GIT_COMMIT\n' "$DIR"
