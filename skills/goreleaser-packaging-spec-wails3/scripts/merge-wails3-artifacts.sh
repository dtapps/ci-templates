#!/bin/sh
# Wails3 产物合并脚本：把各系统 CI job 的 dist 合成一份发布目录。
#
# 各系统只产出本平台的产物（见 goreleaser-packaging-spec-wails3 §5），
# 合并 job 用本脚本收拢，生成更新清单 manifest.json，再统一重算 SHA256SUMS。
#
# 用法：
#   sh scripts/merge-wails3-artifacts.sh [选项] <输入目录>...
#   sh scripts/merge-wails3-artifacts.sh -o dist-linux/dist dist-darwin/dist dist-windows/dist
#   sh scripts/merge-wails3-artifacts.sh -o dist --version 1.2.3 --expect expected.txt artifact-*/
#
# 选项：
#   -o, --out DIR      输出目录（默认 dist；不存在会自动创建）
#       --version VER  更新清单里的版本号，默认取 RAW_VERSION
#       --no-manifest  不生成 manifest.json
#       --expect FILE  核对产物名集合：FILE 每行一个文件名，# 开头为注释；
#                      比对的是「收拢进来的产物名」，不含 manifest.json 与 SHA256SUMS。
#                      缺失与多余都会报错并列出。
#   -h, --help         显示帮助
#
# 处理规则：
#   1. 递归收集每个输入目录下的普通文件，按文件名平铺到输出目录；
#   2. 同名同 sha256：视为重复，只保留一份；
#   3. 同名不同 sha256：直接失败（不同系统不该产出同名不同内容的文件）；
#   4. 丢弃输入自带的 SHA256SUMS / checksums.txt 与 manifest.json（都在合并后重算），
#      以及 GoReleaser 写进 dist 的 artifacts.json / metadata.json / config.yaml；
#   5. 丢弃输入自带的 BUILD_TIME / GIT_COMMIT（各系统取值不同，交给合并后的步骤另行生成）；
#   6. 有版本号时用 wails3 updater manifest 生成 manifest.json，只纳入 .zip / .tar.gz / .tgz；
#   7. 计算 sha256，写入并自校验 SHA256SUMS（manifest.json 也在内）。
#
# 环境变量：
#   RAW_VERSION             版本号（Makefile 的 GORELEASER_ENV 会注入），等价于 --version
#   WAILS3                   wails3 可执行文件，默认 wails3
#   WAILS3_UPDATER_CHANNEL   发布通道（可选，如 stable / beta）
#   WAILS3_UPDATER_KEY       签名私钥路径（可选；不给就只写摘要不签名）
#   WAILS3_UPDATER_PUBKEY    验签公钥（可选；默认取 <KEY>.pub）
#   WAILS3_UPDATER_URL_PREFIX 制品 URL 前缀（可选；默认相对清单所在目录）
#   WAILS3_UPDATER_NOTES    发行说明 Markdown 文件（可选）
#   SHA256SUMS_COMMENTS      写入清单的额外注释，按行分隔（每行自动加 "# "）。
#
# 退出码：0 成功；1 失败。可重复执行，结果一致。
#
# ⚠️ 本文件必须保持 POSIX sh 语法：CNB 的 stage 默认用 sh（dash/ash）。

set -eu

die() {
  printf '错误：%s\n' "$*" >&2
  exit 1
}

info() { printf '==> %s\n' "$*"; }
warn() { printf '⚠ %s\n' "$*" >&2; }

usage() {
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
}

case "${1:-}" in
  -h | --help)
    usage
    exit 0
    ;;
esac

OUT='dist'
EXPECT=''
INPUTS=''
MANIFEST_VERSION=${RAW_VERSION:-}
NO_MANIFEST=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    -o | --out | --output)
      [ "$#" -ge 2 ] || die "$1 缺少参数"
      OUT=$2
      shift 2
      ;;
    --version)
      [ "$#" -ge 2 ] || die '--version 缺少参数'
      MANIFEST_VERSION=$2
      shift 2
      ;;
    --no-manifest)
      NO_MANIFEST=1
      shift
      ;;
    --expect)
      [ "$#" -ge 2 ] || die '--expect 缺少参数'
      EXPECT=$2
      shift 2
      ;;
    --)
      shift
      while [ "$#" -gt 0 ]; do
        INPUTS="${INPUTS}${INPUTS:+
}$1"
        shift
      done
      ;;
    -*)
      die "未知选项：$1（--help 查看用法）"
      ;;
    *)
      INPUTS="${INPUTS}${INPUTS:+
}$1"
      shift
      ;;
  esac
done

[ -n "$INPUTS" ] || die '至少给一个输入目录（--help 查看用法）'

# 解析成绝对路径（fs 里 CDPATH 有值时 cd 会打印额外内容，这里先清掉）
resolve_dir() {
  (
    unset CDPATH
    cd -- "$1" && pwd
  )
}

mkdir -p "$OUT" || die "无法创建输出目录：$OUT"
OUT_ABS=$(resolve_dir "$OUT") || die "无法进入输出目录：$OUT"

TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/merge-wails3.XXXXXX") || die '无法创建临时目录'
trap 'rm -rf "$TMP_DIR"' 0 1 2 15

# sha256 计算：优先 GNU sha256sum，其次 macOS shasum，最后 openssl
hash_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$1" | awk '{print $NF}'
  else
    die '找不到 sha256sum / shasum -a 256 / openssl dgst -sha256'
  fi
}

# 写 <目录>/SHA256SUMS：裸文件名、按名排序、每行 "<sha256>  <文件名>"。
# 只排除清单自身；注释来自 SHA256SUMS_COMMENTS（按行追加 "# "）。
write_checksums() {
  _wc_dir=$1
  _wc_tmp="$_wc_dir/.SHA256SUMS.tmp.$$"

  (
    cd "$_wc_dir" || exit 1
    {
      for _wc_f in * .[!.]* ..?*; do
        [ -f "$_wc_f" ] || continue
        # 跳过清单自身与正在写的临时文件（重定向先建文件，会被 glob 看到）
        case "$_wc_f" in
          SHA256SUMS | .SHA256SUMS.tmp.*) continue ;;
        esac
        printf '%s\n' "$_wc_f"
      done
    } | LC_ALL=C sort | while IFS= read -r _wc_f; do
      printf '%s  %s\n' "$(hash_file "$_wc_f")" "$_wc_f"
    done

    printf '%s\n' "${SHA256SUMS_COMMENTS:-}" | while IFS= read -r _wc_c; do
      [ -n "$_wc_c" ] || continue
      case "$_wc_c" in
        \#*) printf '%s\n' "$_wc_c" ;;
        *) printf '# %s\n' "$_wc_c" ;;
      esac
    done
  ) >"$_wc_tmp" || {
    rm -f "$_wc_tmp"
    return 1
  }

  mv -f "$_wc_tmp" "$_wc_dir/SHA256SUMS"
}

# 逐行重算比对，确认清单与实际文件一致；输出与 sha256sum -c 相同的 "<文件名>: OK"。
verify_checksums() {
  _vc_dir=$1
  (
    cd "$_vc_dir" || exit 1
    while IFS= read -r _vc_line; do
      case "$_vc_line" in
        '' | \#*) continue ;;
      esac
      _vc_want=${_vc_line%% *}
      _vc_name=${_vc_line#*  }
      _vc_got=$(hash_file "$_vc_name") || exit 1
      if [ "$_vc_got" != "$_vc_want" ]; then
        printf '校验失败：%s\n' "$_vc_name" >&2
        exit 1
      fi
      printf '%s: OK\n' "$_vc_name"
    done <SHA256SUMS
  )
}

collected=0
deduped=0
in_place=0
dropped_meta=0

for input in $INPUTS; do
  [ -d "$input" ] || die "输入目录不存在：$input"

  # 递归收集，路径排序保证多次运行顺序一致
  find "$input" -type f -print | LC_ALL=C sort >"$TMP_DIR/list"

  while IFS= read -r src; do
    base=${src##*/}
    case "$base" in
      # 清单在合并后统一重算；这三个是 GoReleaser 写进 dist 的元数据，不是发布产物
      .* | SHA256SUMS | checksums.txt | manifest.json | artifacts.json | metadata.json | config.yaml) continue ;;
      BUILD_TIME | GIT_COMMIT)
        dropped_meta=$((dropped_meta + 1))
        continue
        ;;
    esac

    # 输入目录本身就是输出目录时（重复执行）跳过，避免 cp 到自身
    src_dir=$(resolve_dir "$(dirname -- "$src")") || continue
    if [ "$src_dir" = "$OUT_ABS" ]; then
      in_place=$((in_place + 1))
      continue
    fi

    dest="$OUT/$base"
    if [ -e "$dest" ]; then
      if [ "$(hash_file "$src")" = "$(hash_file "$dest")" ]; then
        deduped=$((deduped + 1))
        continue
      fi
      die "同名文件内容不同：$base
  已有：$dest
  新到：$src
两个系统产出了同名不同内容的文件，请确认 <APP> 与版本号是否一致，或先清空 $OUT 再重跑。"
    fi

    cp -f "$src" "$dest" || die "复制失败：$src → $dest"
    collected=$((collected + 1))
  done <"$TMP_DIR/list"
done

[ "$collected" -gt 0 ] || [ "$deduped" -gt 0 ] || [ "$in_place" -gt 0 ] \
  || die "输入目录里没有可用的产物"

# ── 产物名集合核对（在生成派生文件之前做，不一致时不留下半成品）────────
if [ -n "$EXPECT" ]; then
  [ -r "$EXPECT" ] || die "无法读取 --expect 清单：${EXPECT}"

  sed 's/^[[:space:]]*//; s/[[:space:]]*$//' "$EXPECT" \
    | grep -v '^#' | grep -v '^$' | LC_ALL=C sort -u >"$TMP_DIR/expected" || true

  {
    for f in "$OUT"/*; do
      [ -f "$f" ] || continue
      base=${f##*/}
      case "$base" in
        SHA256SUMS | manifest.json) continue ;;
      esac
      printf '%s\n' "$base"
    done
  } | LC_ALL=C sort -u >"$TMP_DIR/actual"

  comm -23 "$TMP_DIR/expected" "$TMP_DIR/actual" >"$TMP_DIR/missing" || true
  comm -13 "$TMP_DIR/expected" "$TMP_DIR/actual" >"$TMP_DIR/extra" || true

  if [ -s "$TMP_DIR/missing" ] || [ -s "$TMP_DIR/extra" ]; then
    [ ! -s "$TMP_DIR/missing" ] || warn "清单里有、产物里没有：$(tr '\n' ' ' <"$TMP_DIR/missing")"
    [ ! -s "$TMP_DIR/extra" ] || warn "产物里有、清单里没有：$(tr '\n' ' ' <"$TMP_DIR/extra")"
    die "产物集合与 --expect 不一致：${EXPECT}"
  fi
  info "产物集合与 --expect 一致（${EXPECT}）"
fi

assets=0
for f in "$OUT"/*; do
  [ -f "$f" ] || continue
  base=${f##*/}
  case "$base" in
    SHA256SUMS | manifest.json) continue ;;
  esac
  assets=$((assets + 1))
done

# ── 更新清单（endpoint provider 读取）────────────────────────────────
# 只把更新器支持的归档写进清单：.zip / .tar.gz / .tgz。
# 安装包（deb/rpm/Arch/dmg/NSIS）更新器无法安装，进了清单会被选中后失败。
manifest_artifacts=0
if [ "$NO_MANIFEST" = '1' ]; then
  info '已跳过更新清单（--no-manifest）'
elif [ -z "$MANIFEST_VERSION" ]; then
  info '未提供版本号（RAW_VERSION / --version），跳过更新清单'
else
  case "$MANIFEST_VERSION" in
    [0-9]* | [vV][0-9]*) ;;
    *) die "版本号不像 semver：${MANIFEST_VERSION}（用 VERSION=vX.Y.Z 或 --version 传入）" ;;
  esac

  WAILS3_BIN=${WAILS3:-wails3}
  command -v "$WAILS3_BIN" >/dev/null 2>&1 || die "找不到 ${WAILS3_BIN} 命令"

  # 清空位置参数，改用来装清单文件与参数
  set -- -version "$MANIFEST_VERSION"
  [ -z "${WAILS3_UPDATER_CHANNEL:-}" ] || set -- "$@" -channel "$WAILS3_UPDATER_CHANNEL"
  [ -z "${WAILS3_UPDATER_KEY:-}" ] || set -- "$@" -key "$WAILS3_UPDATER_KEY"
  [ -z "${WAILS3_UPDATER_URL_PREFIX:-}" ] || set -- "$@" -url-prefix "$WAILS3_UPDATER_URL_PREFIX"
  [ -z "${WAILS3_UPDATER_NOTES:-}" ] || set -- "$@" -notes-file "$WAILS3_UPDATER_NOTES"
  set -- "$@" -output "$OUT/manifest.json"

  for f in "$OUT"/*; do
    [ -f "$f" ] || continue
    case "$f" in
      *.zip | *.tar.gz | *.tgz)
        set -- "$@" "$f"
        manifest_artifacts=$((manifest_artifacts + 1))
        ;;
    esac
  done
  [ "$manifest_artifacts" -gt 0 ] || die "没有可写入更新清单的归档（${OUT} 下没有 .zip / .tar.gz / .tgz）"

  "$WAILS3_BIN" updater manifest "$@" || die '生成 manifest.json 失败'

  # 有公钥就按出厂应用的方式验一遍；签名清单缺公钥时这里会失败，正是要拦的情况
  pubkey=${WAILS3_UPDATER_PUBKEY:-}
  if [ -z "$pubkey" ] && [ -n "${WAILS3_UPDATER_KEY:-}" ] && [ -f "${WAILS3_UPDATER_KEY}.pub" ]; then
    pubkey="${WAILS3_UPDATER_KEY}.pub"
  fi
  if [ -n "$pubkey" ]; then
    "$WAILS3_BIN" updater verify -manifest "$OUT/manifest.json" -publickey "$pubkey" \
      || die 'manifest.json 验签失败'
  else
    "$WAILS3_BIN" updater verify -manifest "$OUT/manifest.json" || die 'manifest.json 摘要校验失败'
  fi
fi

# ── 统一重算 SHA256SUMS ─────────────────────────────────────────────
write_checksums "$OUT" || die '生成 SHA256SUMS 失败'
verify_checksums "$OUT" || die 'SHA256SUMS 校验失败'
checksum_entries=$(awk '!/^#/ {n++} END {print n+0}' "$OUT/SHA256SUMS")

if [ "$dropped_meta" -gt 0 ]; then
  warn "已跳过 ${dropped_meta} 个 BUILD_TIME / GIT_COMMIT（各系统取值不同）；需要时在合并后单独生成并重算清单"
fi

info "收拢 ${collected} 个，同名同内容去重 ${deduped} 个，已在输出目录 ${in_place} 个，产物 ${assets} 个"
if [ "$manifest_artifacts" -gt 0 ]; then
  info "更新清单：${OUT}/manifest.json（${manifest_artifacts} 个归档，版本 ${MANIFEST_VERSION}）"
fi
info "输出目录：${OUT}（SHA256SUMS 收录 ${checksum_entries} 个文件）"
