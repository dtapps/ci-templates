#!/bin/sh
# Wails3 安装包整理脚本：把 wails3 package 的产物改名到 spec §4.2 的契约名。
#
# 放置位置：<repo>/scripts/package-wails3.sh
# 调用方式（由 Makefile 的 wails3-package / goreleaser-wails3 目标调用）：
#   $(GORELEASER_ENV) APP_NAME=<APP> GOOS=linux GOARCH=amd64 sh scripts/package-wails3.sh
#
# 只负责改名与复制：从 WAILS3_PACKAGE_DIR 里挑出安装包，复制成
#   <APP>-<RawVersion>-<os>-<arch>.<ext>
# 到 WAILS3_DIST_DIR。主归档由 GoReleaser 产出，本脚本不碰。
#
# 必填：
#   APP_NAME 应用名
# 可选：
#   RAW_VERSION              去 v 的版本号；缺省回退 GORELEASER_CURRENT_TAG / 报错
#   GOOS / GOARCH            目标平台；缺省用 go env
#   WAILS3_PACKAGE_DIR       安装包目录，默认 bin
#   WAILS3_DIST_DIR          输出目录，默认 dist
#   WAILS3_INSTALLER_EXTS    安装包扩展名，空格分隔，默认 "AppImage deb rpm pkg.tar.zst dmg exe msix"
#   WAILS3_IGNORE_GLOBS      允许忽略的额外文件 glob，空格分隔（如 "*.log"）
#   WAILS3_STRICT=1          发现未知文件时直接失败（默认就是失败，设 0 可降级为警告）
set -eu

die() {
  printf '❌ %s\n' "$*" >&2
  exit 1
}

APP_NAME="${APP_NAME:-}"
[ -n "$APP_NAME" ] || die "缺少 APP_NAME（应用名）"

PKG_DIR="${WAILS3_PACKAGE_DIR:-bin}"
DIST_DIR="${WAILS3_DIST_DIR:-dist}"
EXTS="${WAILS3_INSTALLER_EXTS:-AppImage deb rpm pkg.tar.zst dmg exe msix}"
IGNORES="${WAILS3_IGNORE_GLOBS:-}"
STRICT="${WAILS3_STRICT:-1}"

GOOS="${GOOS:-$(go env GOOS 2>/dev/null || true)}"
GOARCH="${GOARCH:-$(go env GOARCH 2>/dev/null || true)}"
[ -n "$GOOS" ] || die "缺少 GOOS（传环境变量或安装 go 工具链）"
[ -n "$GOARCH" ] || die "缺少 GOARCH（传环境变量或安装 go 工具链）"

VERSION="${RAW_VERSION:-}"
if [ -z "$VERSION" ]; then
  TAG="${GORELEASER_CURRENT_TAG:-}"
  [ -n "$TAG" ] || die "缺少 RAW_VERSION（由 Makefile 的 GORELEASER_ENV 注入）或 GORELEASER_CURRENT_TAG"
  VERSION=$(printf '%s' "$TAG" | sed 's|^refs/tags/||; s|^v||')
fi
[ -n "$VERSION" ] || die "版本为空，无法生成产物名"

[ -d "$PKG_DIR" ] || die "安装包目录不存在：$PKG_DIR（先跑 wails3 package）"
mkdir -p "$DIST_DIR"

# 扩展名是否在允许列表里（大小写敏感，与 wails3 输出一致）。
ext_allowed() {
  for _e in $EXTS; do
    [ "$_e" = "$1" ] && return 0
  done
  return 1
}

# 是否命中忽略 glob（case 里不引用变量，才能当 glob 用）。
ignored() {
  for _p in $IGNORES; do
    # shellcheck disable=SC2254  # 这里就是要按 glob 匹配
    case "$1" in
      $_p) return 0 ;;
    esac
  done
  return 1
}

copied=0
unknown=''
suffixes=''

for f in "$PKG_DIR"/*; do
  [ -f "$f" ] || continue
  base=${f##*/}
  # 应用本体不是安装包：linux/macOS 无扩展名，windows 是 <APP>.exe。
  [ "$base" = "$APP_NAME" ] && continue
  [ "$base" = "$APP_NAME.exe" ] && continue
  case "$base" in
    .*) continue ;;
  esac
  ignored "$base" && continue

  ext=${base##*.}
  # Arch 包是复合扩展名，不能只取最后一段
  case "$base" in
    *.pkg.tar.zst) ext='pkg.tar.zst' ;;
  esac
  if ! ext_allowed "$ext"; then
    unknown="${unknown}${base}
"
    continue
  fi

  # 同一扩展名只能有一个来源，否则无法确定该用哪个。
  case " $suffixes " in
    *" $ext "*)
      die "安装包扩展名冲突：$PKG_DIR 下有多个 .$ext（$(printf '%s' "$suffixes" | tr ' ' ',')），请先清理旧产物"
      ;;
  esac
  suffixes="$suffixes $ext"

  target="$DIST_DIR/$APP_NAME-$VERSION-$GOOS-$GOARCH.$ext"
  cp -f "$f" "$target"
  copied=$((copied + 1))
  printf '==> %s → %s\n' "$base" "$target"
done

if [ -n "$unknown" ]; then
  if [ "$STRICT" = "1" ]; then
    printf '%s' "$unknown" | while IFS= read -r u; do
      printf '    %s\n' "$u" >&2
    done
    die "上面这些文件既不是安装包也不在忽略列表里（用 WAILS3_IGNORE_GLOBS 放行，或设 WAILS3_STRICT=0）"
  fi
  printf '⚠ 忽略未识别的文件：%s\n' "$(printf '%s' "$unknown" | tr '\n' ' ')" >&2
fi

if [ "$copied" -eq 0 ]; then
  printf '⚠ 未发现安装包（%s 下没有 %s）；macOS 只产出 .app 时属正常，主归档由 GoReleaser 负责\n' "$PKG_DIR" "$EXTS" >&2
fi
