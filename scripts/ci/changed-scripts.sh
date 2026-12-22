#!/usr/bin/env bash
# 判断 scripts 目录相对上一个发布 Tag 是否有变化：无变化时发布流水线跳过 dist、打包与发布。
#
# 用法：
#   changed-scripts.sh [--tag <tag>] [--base <ref>] [--all]
#
# stdout 有变化时打印 scripts，无变化时为空；诊断信息一律走 stderr。
#
# 判定规则：
#   1. 基线：--base 指定的 ref；否则取 <tag> 父提交之前最近的 Tag（排除当前 tag）；
#      没有 --tag 时取 HEAD^ 之前最近的 Tag，再退到 HEAD 之前最近的 Tag。
#   2. scripts 目录在 <基线>..HEAD 之间有任意文件差异，或基线里根本没有 scripts → 有变化。
#   3. 取不到基线（首次发布 / 历史不可用 / 基线正好是 HEAD）→ 按有变化处理，
#      宁可多发一次也不漏发。
#   4. CNB 默认浅克隆，基线解析失败时会尽力 `git fetch --unshallow --tags` 补全。
#
# 强制按有变化处理：--all 或 PUBLISH_ALL_SCRIPTS=true。
#
# 只比较提交之间的差异（git diff <基线> HEAD），不读工作区，
# 所以调用方必须在本轮改写 package.json / dist 之前执行。
set -euo pipefail

log() { printf '%s\n' "$*" >&2; }

usage() {
  printf '用法：%s [--tag <tag>] [--base <ref>] [--all]\n' "${0##*/}" >&2
  printf '输出：有变化时打印 scripts（stdout），无变化不输出；诊断信息走 stderr。\n' >&2
}

tag="${SCRIPTS_TAG:-${TAG:-}}"
base=""
force_all=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --tag)
      if [ "$#" -lt 2 ]; then
        log "错误：--tag 需要一个参数"
        exit 2
      fi
      tag="$2"
      shift 2
      ;;
    --base)
      if [ "$#" -lt 2 ]; then
        log "错误：--base 需要一个参数"
        exit 2
      fi
      base="$2"
      shift 2
      ;;
    --all)
      force_all=1
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    --)
      shift
      break
      ;;
    -*)
      log "错误：未知参数 $1"
      usage
      exit 2
      ;;
    *)
      log "错误：不接受位置参数 $1"
      usage
      exit 2
      ;;
  esac
done

if [ "$#" -gt 0 ]; then
  log "错误：不接受位置参数 $*"
  usage
  exit 2
fi

case "${PUBLISH_ALL_SCRIPTS:-}" in
  1 | true | TRUE | True | yes | YES) force_all=1 ;;
esac

emit_changed() {
  printf 'scripts\n'
}

if [ "$force_all" -eq 1 ]; then
  log "已指定强制发布：scripts 按有变更处理"
  emit_changed
  exit 0
fi

if ! command -v git >/dev/null 2>&1 || ! git rev-parse --git-dir >/dev/null 2>&1; then
  log "没有可用的 git 仓库，无法判断变更：按有变更处理"
  emit_changed
  exit 0
fi

# 取 $1 之前最近的 Tag，并排除 $2（当前发布 Tag，避免把当前 Tag 当成基线）。
prev_tag_before() {
  local from="$1" exclude="${2:-}" out=""
  if [ -n "$exclude" ]; then
    out="$(git describe --tags --abbrev=0 --exclude "$exclude" "$from" 2>/dev/null || true)"
  else
    out="$(git describe --tags --abbrev=0 "$from" 2>/dev/null || true)"
  fi
  printf '%s' "$out"
}

base_sha=""

resolve_base() {
  local ref=""
  base_sha=""
  if [ -n "$base" ]; then
    ref="$base"
  elif [ -n "$tag" ] && git rev-parse -q --verify "refs/tags/${tag}^{commit}" >/dev/null 2>&1; then
    ref="$(prev_tag_before "refs/tags/${tag}^" "$tag")"
    if [ -z "$ref" ]; then
      log "Tag ${tag} 之前找不到更早的 Tag（首次发布或本地历史不全）"
      return 1
    fi
  else
    ref="$(prev_tag_before "HEAD^" "$tag")"
    if [ -z "$ref" ]; then
      ref="$(prev_tag_before "HEAD" "$tag")"
    fi
  fi
  [ -n "$ref" ] || return 1
  base_sha="$(git rev-parse -q --verify "${ref}^{commit}" 2>/dev/null || true)"
  [ -n "$base_sha" ] || return 1
  log "比较基线：${ref}（${base_sha:0:10}）"
  return 0
}

# 尽力补全历史与 Tag；失败只告警，后面按「有变更」兜底。
fetch_history() {
  if [ "$(git rev-parse --is-shallow-repository 2>/dev/null || echo false)" = "true" ]; then
    log "当前是浅克隆，尝试补全历史与 Tag"
    git fetch --quiet --tags --unshallow origin >/dev/null 2>&1 \
      || git fetch --quiet --tags --depth=1000 origin >/dev/null 2>&1 \
      || log "补全历史失败，仅用本地已有信息"
  else
    log "尝试获取远端 Tag"
    git fetch --quiet --tags origin >/dev/null 2>&1 || log "获取 Tag 失败，仅用本地已有信息"
  fi
}

if ! resolve_base; then
  fetch_history
  if ! resolve_base; then
    log "无法确定基线（首次发布或 git 历史不可用）：按有变更处理"
    emit_changed
    exit 0
  fi
fi

head_sha="$(git rev-parse HEAD)"
if [ "$base_sha" = "$head_sha" ]; then
  log "基线与 HEAD 是同一个提交（${base_sha:0:10}），无法判断变更：按有变更处理"
  emit_changed
  exit 0
fi

# 基线里没有 scripts 目录 → 按新增处理
if ! git cat-file -e "${base_sha}:scripts" >/dev/null 2>&1; then
  log "+ scripts（基线中不存在，按新增处理）"
  emit_changed
  exit 0
fi

# 目录下任意文件有差异就算有变更；git diff 出错也按有变更处理，避免漏发
if git diff --quiet "$base_sha" HEAD -- scripts >/dev/null 2>&1; then
  log "- scripts（无变更，跳过发布与打包）"
  exit 0
else
  log "+ scripts（有变更）"
  emit_changed
  exit 0
fi
