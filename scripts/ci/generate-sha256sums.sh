#!/bin/sh
# 通用 SHA256SUMS 生成器（跨仓库通用，复制本文件到 scripts/ci/ 即可）。
#
# 只负责把目录里的普通文件按文件名排序算 sha256，写成清单。
# 不写任何产物、不认得业务变量：BUILD_TIME 由 generate-build-time.sh 写出，GIT_COMMIT 由
# generate-git-commit.sh 写出；需要在清单里记录发布信息时用 --comment 传入。
#
# 输出裸文件名（无 ./ 前缀，updater 可直接解析）；排除清单自身与 checksums.txt；
# 按文件名排序保证清单稳定；"# " 开头的注释行由 sha256sum 自行忽略；
# 生成后默认立刻跑一遍 sha256sum -c 自校验（--no-verify 可跳过）。
#
# 用法：
#   sh scripts/ci/generate-sha256sums.sh [选项] [目录]      # 目录默认 .
#   sh scripts/ci/generate-sha256sums.sh dist
#   sh scripts/ci/generate-sha256sums.sh dist/oci --include 'ikuai-linux-*'
#   sh scripts/ci/generate-sha256sums.sh release --comment "channel=stable"
#
# 选项：
#   -o, --output NAME       校验文件名（相对目录，默认 SHA256SUMS；只允许文件名，不含 /）
#   -i, --include GLOB      只纳入匹配文件（可重复；默认纳入目录内全部普通文件）
#   -x, --exclude GLOB      排除匹配文件（可重复；内置排除仍生效，除非 --no-default-excludes）
#   --no-default-excludes   关闭内置排除（清单自身 / checksums.txt）
#   --comment TEXT          追加一行 "# TEXT"（可重复；发布信息一律用这个传）
#   --no-verify             跳过生成后的 sha256sum -c 自校验
#   -h, --help              显示帮助
#
# 环境变量（不传选项也能在 CI 里直接配）：
#   ARTIFACT_DIR            产物目录，等价于位置参数（位置参数优先）
#   SHA256SUMS_COMMENTS     额外注释，按行分隔（每行自动加 "# "）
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
Usage: sh generate-sha256sums.sh [options] [DIR]

  -o, --output NAME       校验文件名（默认 SHA256SUMS，不含 /）
  -i, --include GLOB      只纳入匹配文件（可重复）
  -x, --exclude GLOB      排除匹配文件（可重复）
      --no-default-excludes  关闭内置排除（清单自身与 checksums.txt）
      --comment TEXT      追加一行 "# TEXT"（可重复）
      --no-verify         跳过生成后的自校验
  -h, --help              显示帮助

环境变量：ARTIFACT_DIR、SHA256SUMS_COMMENTS（按行分隔）。
EOF
}

# ── 参数解析 ─────────────────────────────────────────────────────────
DIR="${ARTIFACT_DIR:-.}"
OUTPUT='SHA256SUMS'
INCLUDES=''
EXCLUDES=''
EXTRA_COMMENTS=''
NO_DEFAULT_EXCLUDES=0
VERIFY=1
POSITIONAL=''

while [ $# -gt 0 ]; do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    -o | --output)
      [ $# -ge 2 ] || die "--output 缺少参数"
      OUTPUT=$2
      shift 2
      ;;
    -i | --include)
      [ $# -ge 2 ] || die "--include 缺少参数"
      INCLUDES="${INCLUDES}${2}
"
      shift 2
      ;;
    -x | --exclude)
      [ $# -ge 2 ] || die "--exclude 缺少参数"
      EXCLUDES="${EXCLUDES}${2}
"
      shift 2
      ;;
    --no-default-excludes)
      NO_DEFAULT_EXCLUDES=1
      shift
      ;;
    --comment)
      [ $# -ge 2 ] || die "--comment 缺少参数"
      EXTRA_COMMENTS="${EXTRA_COMMENTS}${2}
"
      shift 2
      ;;
    --no-verify)
      VERIFY=0
      shift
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
[ -d "$DIR" ] || die "目录不存在：$DIR"
case "$OUTPUT" in
  '' | */*) die "--output 只能是不含 / 的文件名：$OUTPUT" ;;
esac

# ── 工具与通用函数 ───────────────────────────────────────────────────
# 优先 GNU sha256sum，其次 macOS shasum，最后 openssl（统一输出为
# "<hash>  <文件名>"，与 sha256sum 风格一致）。
if command -v sha256sum >/dev/null 2>&1; then
  HASH_TOOL=sha256sum
elif command -v shasum >/dev/null 2>&1; then
  HASH_TOOL=shasum
elif command -v openssl >/dev/null 2>&1; then
  HASH_TOOL=openssl
else
  die '找不到 sha256sum / shasum -a 256 / openssl dgst -sha256'
fi

hash_file() {
  case "$HASH_TOOL" in
    sha256sum) sha256sum "$1" ;;
    shasum) shasum -a 256 "$1" ;;
    openssl)
      _hash=$(openssl dgst -sha256 "$1" | awk '{print $NF}')
      printf '%s  %s\n' "$_hash" "$1"
      ;;
  esac
}

# verify_checksums <清单文件>；调用方已 cd 到产物目录，文件名均为裸名。
verify_checksums() {
  case "$HASH_TOOL" in
    sha256sum) sha256sum -c "$1" ;;
    shasum) shasum -a 256 -c "$1" ;;
    openssl)
      while IFS= read -r _verify_line; do
        [ -n "$_verify_line" ] || continue
        _verify_want=${_verify_line%% *}
        _verify_name=${_verify_line#*  }
        _verify_got=$(openssl dgst -sha256 "$_verify_name" | awk '{print $NF}')
        [ "$_verify_got" = "$_verify_want" ] || die "校验失败：$_verify_name"
        printf '%s: OK\n' "$_verify_name"
      done <"$1"
      ;;
  esac
}

# matches_any <文件名> <按行分隔的 glob 列表>
# 命中任一 pattern 返回 0，否则返回 1。case 里不引用 $pattern，才能当 glob 用。
matches_any() {
  _match_name=$1
  _match_patterns=$2
  [ -n "$_match_patterns" ] || return 1
  printf '%s\n' "$_match_patterns" | (
    while IFS= read -r _match_pat; do
      [ -n "$_match_pat" ] || continue
      # shellcheck disable=SC2254  # 这里就是要按 glob 匹配 --include/--exclude 的 pattern
      case "$_match_name" in
        $_match_pat) exit 0 ;;
      esac
    done
    exit 1
  )
}

# ── 组装注释与排除规则 ───────────────────────────────────────────────
COMMENTS=${SHA256SUMS_COMMENTS:-}
[ -z "$COMMENTS" ] || COMMENTS="${COMMENTS}
"
[ -z "$EXTRA_COMMENTS" ] || COMMENTS="${COMMENTS}${EXTRA_COMMENTS}"

ALL_EXCLUDES=''
if [ "$NO_DEFAULT_EXCLUDES" -eq 0 ]; then
  # 清单自身与 goreleaser 的 checksums.txt 不是可分发的构建产物，默认不纳入校验；
  # 其它文件（含 BUILD_TIME / GIT_COMMIT 这类元数据）是否排除，由调用方用 -x 决定。
  ALL_EXCLUDES="SHA256SUMS
checksums.txt
"
fi
ALL_EXCLUDES="${ALL_EXCLUDES}${EXCLUDES}${OUTPUT}
"

cd "$DIR"
TMP_SUMS=".${OUTPUT}.tmp.$$"
TMP_CHECK=".${OUTPUT}.check.$$"
trap 'rm -f "$TMP_SUMS" "$TMP_CHECK"' 0 1 2 3 15

# ── 枚举、排序、生成 ─────────────────────────────────────────────────
FILES=''
for f in * .[!.]* ..?*; do
  [ -f "$f" ] || continue
  [ -z "$INCLUDES" ] || matches_any "$f" "$INCLUDES" || continue
  matches_any "$f" "$ALL_EXCLUDES" && continue
  FILES="${FILES}${f}
"
done
[ -n "$FILES" ] || die "目录 $DIR 中没有可校验的文件（检查 --include / --exclude）"

printf '%s' "$FILES" | LC_ALL=C sort | while IFS= read -r f; do
  hash_file "$f"
done >"$TMP_SUMS"

printf '%s' "$COMMENTS" | while IFS= read -r c; do
  [ -n "$c" ] || continue
  case "$c" in
    \#*) printf '%s\n' "$c" ;;
    *) printf '# %s\n' "$c" ;;
  esac
done >>"$TMP_SUMS"

mv -f "$TMP_SUMS" "$OUTPUT"

# ── 自校验 ───────────────────────────────────────────────────────────
# GNU sha256sum -c 遇到 # 行会打 "improperly formatted" 警告，先过滤掉注释再验。
COUNT=$(awk '!/^#/ {n++} END {print n+0}' "$OUTPUT")
if [ "$VERIFY" -eq 1 ]; then
  grep -v '^#' "$OUTPUT" >"$TMP_CHECK"
  verify_checksums "$TMP_CHECK"
else
  printf '==> 已跳过自校验（--no-verify）\n'
fi
printf '==> 已生成 %s/%s（%s 个文件）\n' "$DIR" "$OUTPUT" "$COUNT"
