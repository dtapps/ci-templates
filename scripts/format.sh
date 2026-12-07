#!/usr/bin/env bash
#
# 配置与文档类格式化入口：YAML / JSON / SQL / Shell / Markdown / Dockerfile。
#
# 不含 Go / 前端：gofmt、pnpm format 属于必需工具链，缺失应直接失败，
# 由 Makefile 的 format-backend / format-frontend 负责；全量格式化用 `make format`。
#
# 为什么要独立成脚本，而不是写在 Makefile 里：
#   Make 的每个 recipe 行都是独立的 shell，`|| { ...; exit 0; }` 里的 exit 0
#   只结束当前那一行的 shell，make 仍会继续执行后续 recipe 行。于是「工具未安装」
#   的提示打完之后照样往下调用工具，报 "not found" 并让 make 以非 0 退出。
#   放进单个 shell 脚本后，if/else 的分支天然正确：缺失即跳过，不再误报失败。
#
# 用法：
#   scripts/format.sh              # 上述 7 类（不含 Go / 前端）
#   scripts/format.sh yaml         # 仅 YAML
#   scripts/format.sh json         # 仅严格 JSON
#   scripts/format.sh json5        # 仅 JSON5（含注释、无引号 key、尾逗号）
#   scripts/format.sh sql          # 仅 SQL
#   scripts/format.sh shell        # 仅 Shell 脚本
#   scripts/format.sh markdown     # 仅 Markdown
#   scripts/format.sh docker       # 仅 Dockerfile
#
# 移植到其它项目：
#   只改文件顶部的「可自定义配置区」（工具、参数、扫描路径），函数体无需改动。
#
# 环境变量：
#   FORMAT_STRICT=1   工具缺失时以非 0 退出（CI 想强制要求时用）
#
# 工具解析（三段式，见 lib.sh 的 tool_cmd）：
#   1. Go 项目（存在 go.mod）且工具已在 tool 指令里声明 → 用 `go tool <名称>`；
#   2. 否则用 PATH 里的同名命令；
#   3. 两者都没有 → 打印安装提示并跳过（FORMAT_STRICT=1 时失败）。

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

###############################################################################
# 可自定义配置区（复制到其它项目时，只改这一段即可）
#
# - *_CMD / *_INSTALL：工具命令名、缺失时的安装提示（提示只打印，不会执行）
# - *_ARGS：传给工具的参数；数组可以留空，写成 ()
# - *_TARGETS / *_DIRS：路径相对仓库根目录，不存在或配置为空则跳过该步骤
# - *_EXCLUDES：排除模式（case 的 glob 语法，对收集到的文件路径匹配）：
#   写文件可排除单个文件（"./README.md"），写目录内容可排除整片
#   （"./node_modules/*"）。不是具体路径，不做存在性检查，7 个步骤都支持。
# - *_GLOB：文件名匹配（供 find -name 使用）
#
# 数组统一用 ${arr[@]+"${arr[@]}"} 展开：macOS 自带 bash 3.2 在 set -u 下
# 展开空数组会报 unbound variable，这样写才能兼容且允许把数组留空。
###############################################################################

LOG_PREFIX="[Format] "

# 工具命令 / 安装提示
YAMLFMT_CMD="yamlfmt"
YAMLFMT_INSTALL="go install github.com/google/yamlfmt/cmd/yamlfmt@latest"
JSONFMT_CMD="gojq"
JSONFMT_INSTALL="go install github.com/itchyny/gojq/cmd/gojq@latest"
JSON5FMT_CMD="jsonfmt"
JSON5FMT_INSTALL="go install github.com/mitranim/jsonfmt/jsonfmt@latest"
SQLFMT_CMD="sql-formatter"
SQLFMT_INSTALL="go install github.com/wasilibs/go-sql-formatter/v15/cmd/sql-formatter@latest"
MARKDOWNFMT_CMD="markdownfmt"
MARKDOWNFMT_INSTALL="go install github.com/Kunde21/markdownfmt@latest"
SHFMT_CMD="shfmt"
SHFMT_INSTALL="go install mvdan.cc/sh/v3/cmd/shfmt@latest"
DOCKERFMT_CMD="dockerfmt"
DOCKERFMT_INSTALL="go install github.com/reteps/dockerfmt@latest"

# YAML：配置文件（留空或文件不存在则用工具默认配置）、额外参数、目标文件/目录
YAMLFMT_CONF=".yamlfmt"
YAMLFMT_ARGS=()
YAML_TARGETS=(
  ".cnb"
  ".github"
  "announcement-cleanup-15.yml"
  "announcement-cleanup-30.yml"
  "announcement-cleanup-180.yml"
  "announcement-cleanup.yml"
  "cnb-sechook.yml"
  "code-review.yml"
  "code-security-config.yml"
  "codewiki-tag-push.yml"
  "codewiki.yml"
  "knowledge-base-tag-push-issue.yml"
  "knowledge-base.yml"
  "release-cleanup-by-count-5.yml"
  "release-cleanup-by-count-10.yml"
  "release-cleanup-by-count-20.yml"
  "release-cleanup-by-count-30.yml"
  "release-cleanup-by-count-50.yml"
  "release-cleanup-by-days-30.yml"
  "release-cleanup-by-days-180.yml"
  "release-cleanup-by-days.yml"
  "release-cleanup-dry-run.yml"
  "release-cleanup-regex.yml"
  "release-cleanup.yml"
  "sca.yml"
)
YAML_EXCLUDES=()

# JSON：严格 JSON，工具参数（gojq 过滤器）、目标、文件名匹配、排除路径
# 规则：
# - 目录：递归扫描 JSON_GLOB（*.json），受 JSON_EXCLUDES 约束；
# - 文件：按显式路径直接格式化，不看后缀，适合 fpkg 这类无后缀 JSON；
# - JSON_EXCLUDES 同时作用于目录扫描和显式文件；
# - 带注释 / 无引号 key / 尾逗号的 JSON5 不在这里，走下面的 JSON5 步骤。
# JSON_TARGETS=() 即整个步骤跳过；不存在的目标会自动跳过。
JSONFMT_ARGS=(.)
JSON_TARGETS=(
  "package.json"
)
JSON_GLOB="*.json"
JSON_EXCLUDES=()

# JSON5：用 jsonfmt（Go 工具）处理 gojq 无法解析的 JSON5。
# - 它保留注释、无引号 key、尾逗号；-t 表示多行时保留尾逗号；
# - 只收显式文件路径，不做目录扫描；JSON5_TARGETS=() 即跳过。
JSON5FMT_ARGS=(-t)
JSON5_TARGETS=(
  ".github/renovate.json5"
)
JSON5_EXCLUDES=()

# SQL：工具参数（-l 指定方言）、扫描目录/文件、文件名匹配、排除模式
# 当前项目 SQL 快照在 sql/；复制到别的项目时按实际目录改 SQL_TARGETS，
# 不存在的目录会自动跳过，SQL_TARGETS=() 即整个步骤跳过。
SQLFMT_ARGS=(--fix -l sqlite)
SQL_TARGETS=()
SQL_GLOB="*.sql"
SQL_EXCLUDES=()

# Markdown：工具参数、文件名匹配、排除模式
# MARKDOWN_EXCLUDES 是排除模式（见顶部说明），不是待检查的路径，无需存在。
MARKDOWNFMT_ARGS=(-w)
MARKDOWN_GLOB="*.md"
MARKDOWN_EXCLUDES=(
  './.git/*'
)

# Shell：shfmt 参数、目标、文件名匹配、排除路径
# shfmt 收到目录时会自己递归“检测 shell 文件”（不是按后缀），可能扫到
# node_modules/.bin 等外部脚本；这里统一自己收集文件再交给 shfmt：
# - 目录：递归扫描 SHELL_GLOB（*.sh），受 SHELL_EXCLUDES 约束；
# - 文件：按显式路径直接格式化，不看后缀（fpkg/cmd 下都是无后缀脚本）；
# - SHELL_EXCLUDES 同时作用于目录扫描和显式文件。
# SHELL_TARGETS=() 即整个步骤跳过；不存在的目标会自动跳过。
SHFMT_ARGS=(-w -i 2 -ci -bn -s -ln bash)
SHELL_TARGETS=(
  "scripts/"
)
SHELL_GLOB="*.sh"
SHELL_EXCLUDES=()

# Dockerfile：扫描目录、文件名匹配、dockerfmt 参数、排除模式
DOCKER_DIRS=(
  ".cnb"
  ".github"
)
DOCKER_GLOB="Dockerfile*"
DOCKERFMT_ARGS=(-w)
DOCKER_EXCLUDES=()

###############################################################################

STRICT="${FORMAT_STRICT:-0}"

log() {
  printf '%s%s\n' "$LOG_PREFIX" "$*"
}

# skip <工具名> <安装方法> <描述>
# 工具缺失时的处理：默认打印提示后跳过（退出码 0）；FORMAT_STRICT=1 时直接失败。
#
# 注意：本脚本不会自动安装任何工具，第二个参数只是「安装方法」的文字说明，
# 仅供打印，不会被执行。
skip() {
  local tool="$1" install="$2" desc="$3"
  if [ "$STRICT" = "1" ]; then
    printf '%s❌ %s 未安装（FORMAT_STRICT=1，无法跳过）\n' "$LOG_PREFIX" "$tool" >&2
    printf '   本脚本不会自动安装工具，请自行安装后再重试。\n' >&2
    printf '   安装方式: %s\n' "$install" >&2
    return 1
  fi
  printf '%s⚠️  %s 未安装，跳过 %s 格式化。\n' "$LOG_PREFIX" "$tool" "$desc"
  printf '   本脚本不会自动安装工具，如需格式化请自行安装。\n'
  printf '   安装方式: %s\n' "$install"
  case "$install" in
    go\ install\ *)
      printf '   或声明进 go.mod 后由 go tool 运行: go get -tool %s\n' "${install#go install }"
      ;;
  esac
  return 0
}

# targets_exist <标签> <路径...>：过滤掉不存在的目标，存在的写入 FILTERED。
# 配置为空或全部目标不存在时返回 1，调用方据此跳过，不调用工具。
FILTERED=()
targets_exist() {
  local label="$1" p count=0
  shift
  FILTERED=()
  for p in "$@"; do
    if [ -e "$p" ]; then
      FILTERED+=("$p")
      count=$((count + 1))
    else
      log "跳过不存在的 $label 目标: $p"
    fi
  done
  if [ "$count" -eq 0 ]; then
    log "没有可格式化的 $label 目标，跳过。"
    return 1
  fi
  return 0
}

# is_excluded <路径> [排除模式...]：路径是否命中 *_EXCLUDES 里的模式。
#
# 匹配用 [[ ]] 的 glob（不是 case），所以既能排除单个文件（"./README.md"），
# 也能排除整个目录下的内容（"./node_modules/*"）。模式形如 "./x/y" 或 "x/y" 都能用：
# find 输出带 "./" 前缀，而 *_TARGETS 里的路径通常不带，判断时两种形式都比一遍。
# 没有配置排除项时恒返回 1（不排除），调用方无需额外判断。
is_excluded() {
  local path="$1" pat norm
  shift
  case "$path" in
    ./*) norm="$path" ;;
    *) norm="./$path" ;;
  esac
  for pat in "$@"; do
    # 右侧必须保持未加引号才按 glob 匹配（加了引号就变成字面量比较）。
    # shellcheck disable=SC2053
    if [[ $path == $pat || $norm == $pat ]]; then
      return 0
    fi
  done
  return 1
}

fmt_yaml() {
  targets_exist "YAML" ${YAML_TARGETS[@]+"${YAML_TARGETS[@]}"} || return 0
  if ! tool_cmd "$YAMLFMT_CMD"; then
    skip "$YAMLFMT_CMD" "$YAMLFMT_INSTALL" "YAML" || return 1
    return 0
  fi

  local -a yaml_args=()
  if [ -n "$YAMLFMT_CONF" ]; then
    if [ -f "$YAMLFMT_CONF" ]; then
      yaml_args=(-conf "$YAMLFMT_CONF")
    else
      log "未找到 ${YAMLFMT_CONF}，按 ${YAMLFMT_CMD} 默认配置格式化。"
    fi
  fi

  local dir f
  # 自己收集 YAML 文件再交给 yamlfmt：yamlfmt 自带的 -exclude 只按目录名匹配，
  # 与其它步骤统一用 *_EXCLUDES 排除的口径对不上。
  # 目录递归收集，单文件目标直接取用，两者都会先过一遍排除规则。
  local -a yaml_files=()
  for dir in ${FILTERED[@]+"${FILTERED[@]}"}; do
    if [ -d "$dir" ]; then
      while IFS= read -r -d '' f; do
        if is_excluded "$f" ${YAML_EXCLUDES[@]+"${YAML_EXCLUDES[@]}"}; then
          continue
        fi
        yaml_files+=("$f")
      done < <(find "$dir" -type f \( -name '*.yml' -o -name '*.yaml' \) -print0)
    elif [ -f "$dir" ]; then
      if is_excluded "$dir" ${YAML_EXCLUDES[@]+"${YAML_EXCLUDES[@]}"}; then
        log "跳过被排除的 YAML 目标: $dir"
      else
        yaml_files+=("$dir")
      fi
    fi
  done

  if [ "${#yaml_files[@]}" -eq 0 ]; then
    log "没有可格式化的 YAML 文件，跳过。"
    return 0
  fi

  log "使用 ${TOOL_CMD[*]} 格式化 YAML（${#yaml_files[@]} 个文件）..."
  "${TOOL_CMD[@]}" ${yaml_args[@]+"${yaml_args[@]}"} ${YAMLFMT_ARGS[@]+"${YAMLFMT_ARGS[@]}"} "${yaml_files[@]}" || {
    printf '❌ %s 格式化失败\n' "$YAMLFMT_CMD" >&2
    return 1
  }
  log "YAML 格式化完成（${TOOL_CMD[*]}）。"
}

fmt_markdown() {
  if ! tool_cmd "$MARKDOWNFMT_CMD"; then
    skip "$MARKDOWNFMT_CMD" "$MARKDOWNFMT_INSTALL" "Markdown" || return 1
    return 0
  fi

  local f count=0
  log "使用 ${TOOL_CMD[*]} 格式化 Markdown..."
  while IFS= read -r -d '' f; do
    if is_excluded "$f" ${MARKDOWN_EXCLUDES[@]+"${MARKDOWN_EXCLUDES[@]}"}; then
      continue
    fi
    "${TOOL_CMD[@]}" ${MARKDOWNFMT_ARGS[@]+"${MARKDOWNFMT_ARGS[@]}"} "$f" || {
      printf '❌ %s 格式化失败: %s\n' "$MARKDOWNFMT_CMD" "$f" >&2
      return 1
    }
    count=$((count + 1))
  done < <(find . -type f -name "$MARKDOWN_GLOB" -print0)
  if [ "$count" -eq 0 ]; then
    log "没有可格式化的 Markdown 文件，跳过。"
    return 0
  fi
  log "Markdown 格式化完成（${TOOL_CMD[*]}，${count} 个文件）。"
}

fmt_shell() {
  targets_exist "Shell" ${SHELL_TARGETS[@]+"${SHELL_TARGETS[@]}"} || return 0
  if ! tool_cmd "$SHFMT_CMD"; then
    skip "$SHFMT_CMD" "$SHFMT_INSTALL" "Shell" || return 1
    return 0
  fi

  local f p
  # 不把目录直接交给 shfmt：它自带的 detect 会按可执行位/shebang 递归识别，
  # 容易扫进 node_modules/.bin；这里按 SHELL_GLOB + SHELL_EXCLUDES 自己收集。
  local -a shell_files=()
  for p in ${FILTERED[@]+"${FILTERED[@]}"}; do
    if [ -d "$p" ]; then
      while IFS= read -r -d '' f; do
        if is_excluded "$f" ${SHELL_EXCLUDES[@]+"${SHELL_EXCLUDES[@]}"}; then
          continue
        fi
        shell_files+=("$f")
      done < <(find "$p" -type f -name "$SHELL_GLOB" -print0)
    elif [ -f "$p" ]; then
      if is_excluded "$p" ${SHELL_EXCLUDES[@]+"${SHELL_EXCLUDES[@]}"}; then
        log "跳过被排除的 Shell 目标: $p"
      else
        shell_files+=("$p")
      fi
    else
      log "跳过非目录/非文件的 Shell 目标: $p"
    fi
  done

  if [ "${#shell_files[@]}" -eq 0 ]; then
    log "没有可格式化的 Shell 文件，跳过。"
    return 0
  fi

  log "使用 ${TOOL_CMD[*]} 格式化 Shell（${#shell_files[@]} 个文件）..."
  "${TOOL_CMD[@]}" ${SHFMT_ARGS[@]+"${SHFMT_ARGS[@]}"} ${shell_files[@]+"${shell_files[@]}"} || {
    printf '❌ %s 格式化失败\n' "$SHFMT_CMD" >&2
    return 1
  }
  log "Shell 格式化完成（${TOOL_CMD[*]}）。"
}

fmt_docker() {
  targets_exist "Dockerfile" ${DOCKER_DIRS[@]+"${DOCKER_DIRS[@]}"} || return 0
  if ! tool_cmd "$DOCKERFMT_CMD"; then
    skip "$DOCKERFMT_CMD" "$DOCKERFMT_INSTALL" "Dockerfile" || return 1
    return 0
  fi

  local dir f
  # 先收集成列表再一次性交给 dockerfmt：这样调用前就能按 DOCKER_EXCLUDES 过滤。
  local -a docker_files=()
  for dir in ${FILTERED[@]+"${FILTERED[@]}"}; do
    if [ -d "$dir" ]; then
      while IFS= read -r -d '' f; do
        if is_excluded "$f" ${DOCKER_EXCLUDES[@]+"${DOCKER_EXCLUDES[@]}"}; then
          continue
        fi
        docker_files+=("$f")
      done < <(find "$dir" -type f -name "$DOCKER_GLOB" -print0)
    elif [ -f "$dir" ]; then
      if is_excluded "$dir" ${DOCKER_EXCLUDES[@]+"${DOCKER_EXCLUDES[@]}"}; then
        log "跳过被排除的 Dockerfile 目标: $dir"
      else
        docker_files+=("$dir")
      fi
    else
      log "跳过非目录/非文件的 Dockerfile 目标: $dir"
    fi
  done

  if [ "${#docker_files[@]}" -eq 0 ]; then
    log "没有可格式化的 Dockerfile，跳过。"
    return 0
  fi

  log "使用 ${TOOL_CMD[*]} 格式化 Dockerfile（${#docker_files[@]} 个文件）..."
  "${TOOL_CMD[@]}" ${DOCKERFMT_ARGS[@]+"${DOCKERFMT_ARGS[@]}"} "${docker_files[@]}" || {
    printf '❌ %s 格式化失败\n' "$DOCKERFMT_CMD" >&2
    return 1
  }
  log "Dockerfile 格式化完成（${TOOL_CMD[*]}）。"
}

fmt_json() {
  targets_exist "JSON" ${JSON_TARGETS[@]+"${JSON_TARGETS[@]}"} || return 0
  if ! tool_cmd "$JSONFMT_CMD"; then
    skip "$JSONFMT_CMD" "$JSONFMT_INSTALL" "JSON" || return 1
    return 0
  fi

  local f p tmp count=0
  # 目录只扫 JSON_GLOB；显式文件直接加入，不看后缀（fpkg 的配置就是无后缀 JSON）。
  # 两种来源都会先过 JSON_EXCLUDES，所以排除项对显式文件同样生效。
  local -a json_files=()
  for p in ${FILTERED[@]+"${FILTERED[@]}"}; do
    if [ -d "$p" ]; then
      while IFS= read -r -d '' f; do
        if is_excluded "$f" ${JSON_EXCLUDES[@]+"${JSON_EXCLUDES[@]}"}; then
          continue
        fi
        json_files+=("$f")
      done < <(find "$p" -type f -name "$JSON_GLOB" -print0)
    elif [ -f "$p" ]; then
      if is_excluded "$p" ${JSON_EXCLUDES[@]+"${JSON_EXCLUDES[@]}"}; then
        log "跳过被排除的 JSON 目标: $p"
      else
        json_files+=("$p")
      fi
    else
      log "跳过非目录/非文件的 JSON 目标: $p"
    fi
  done

  if [ "${#json_files[@]}" -eq 0 ]; then
    log "没有可格式化的 JSON 文件，跳过。"
    return 0
  fi

  log "使用 ${TOOL_CMD[*]} 格式化 JSON..."
  for f in ${json_files[@]+"${json_files[@]}"}; do
    case "$f" in
      *.json5 | *.jsonc)
        log "跳过 JSON5/JSONC 文件（gojq 不支持，请用 JSON5 步骤）: $f"
        continue
        ;;
    esac
    tmp="$(mktemp "${f}.XXXXXX")" || return 1
    if ! "${TOOL_CMD[@]}" ${JSONFMT_ARGS[@]+"${JSONFMT_ARGS[@]}"} "$f" >"$tmp"; then
      printf '❌ %s 格式化失败: %s\n' "$JSONFMT_CMD" "$f" >&2
      rm -f "$tmp"
      return 1
    fi
    # mktemp 生成的文件是 600，写回而非 mv，避免改变原文件权限。
    if ! cat "$tmp" >"$f"; then
      printf '❌ 写回失败: %s（临时文件保留在 %s）\n' "$f" "$tmp" >&2
      return 1
    fi
    rm -f "$tmp"
    count=$((count + 1))
  done
  if [ "$count" -eq 0 ]; then
    log "没有可格式化的 JSON 文件，跳过。"
    return 0
  fi
  log "JSON 格式化完成（${TOOL_CMD[*]}，${count} 个文件）。"
}

fmt_json5() {
  targets_exist "JSON5" ${JSON5_TARGETS[@]+"${JSON5_TARGETS[@]}"} || return 0
  if ! tool_cmd "$JSON5FMT_CMD"; then
    skip "$JSON5FMT_CMD" "$JSON5FMT_INSTALL" "JSON5" || return 1
    return 0
  fi

  local f tmp count=0
  log "使用 ${TOOL_CMD[*]} 格式化 JSON5..."
  for f in ${FILTERED[@]+"${FILTERED[@]}"}; do
    if [ ! -f "$f" ]; then
      log "跳过非文件的 JSON5 目标: $f"
      continue
    fi
    if is_excluded "$f" ${JSON5_EXCLUDES[@]+"${JSON5_EXCLUDES[@]}"}; then
      log "跳过被排除的 JSON5 目标: $f"
      continue
    fi
    # jsonfmt 从 stdin 读、往 stdout 写；沿用 JSON 步骤的临时文件写回方式保权限。
    tmp="$(mktemp "${f}.XXXXXX")" || return 1
    if ! "${TOOL_CMD[@]}" ${JSON5FMT_ARGS[@]+"${JSON5FMT_ARGS[@]}"} <"$f" >"$tmp"; then
      printf '❌ %s 格式化失败: %s\n' "$JSON5FMT_CMD" "$f" >&2
      rm -f "$tmp"
      return 1
    fi
    if ! cat "$tmp" >"$f"; then
      printf '❌ 写回失败: %s（临时文件保留在 %s）\n' "$f" "$tmp" >&2
      return 1
    fi
    rm -f "$tmp"
    count=$((count + 1))
  done
  if [ "$count" -eq 0 ]; then
    log "没有可格式化的 JSON5 文件，跳过。"
    return 0
  fi
  log "JSON5 格式化完成（${TOOL_CMD[*]}，${count} 个文件）。"
}

fmt_sql() {
  targets_exist "SQL" ${SQL_TARGETS[@]+"${SQL_TARGETS[@]}"} || return 0
  if ! tool_cmd "${SQLFMT_CMD}"; then
    skip "${SQLFMT_CMD}" "${SQLFMT_INSTALL}" "SQL" || return 1
    return 0
  fi

  local dir f count=0
  # 目录递归收集，显式文件直接取用，两者都会先过 SQL_EXCLUDES。
  local -a sql_files=()
  for dir in ${FILTERED[@]+"${FILTERED[@]}"}; do
    if [ -d "$dir" ]; then
      while IFS= read -r -d '' f; do
        if is_excluded "$f" ${SQL_EXCLUDES[@]+"${SQL_EXCLUDES[@]}"}; then
          continue
        fi
        sql_files+=("$f")
      done < <(find "$dir" -type f -name "${SQL_GLOB}" -print0)
    elif [ -f "$dir" ]; then
      if is_excluded "$dir" ${SQL_EXCLUDES[@]+"${SQL_EXCLUDES[@]}"}; then
        log "跳过被排除的 SQL 目标: $dir"
      else
        sql_files+=("$dir")
      fi
    else
      log "跳过非目录/非文件的 SQL 目标: $dir"
    fi
  done

  log "使用 ${TOOL_CMD[*]} 格式化 SQL（${#sql_files[@]} 个文件）..."
  for f in ${sql_files[@]+"${sql_files[@]}"}; do
    "${TOOL_CMD[@]}" ${SQLFMT_ARGS[@]+"${SQLFMT_ARGS[@]}"} "$f" || {
      printf '❌ %s 格式化失败: %s\n' "${SQLFMT_CMD}" "$f" >&2
      return 1
    }
    count=$((count + 1))
  done
  if [ "$count" -eq 0 ]; then
    log "没有可格式化的 SQL 文件，跳过。"
  fi
  log "SQL 格式化完成（${TOOL_CMD[*]}，${count} 个文件）。"
}

main() {
  case "${1:-all}" in
    yaml)
      run_step "YAML 格式化" fmt_yaml
      ;;
    json)
      run_step "JSON 格式化" fmt_json
      ;;
    json5)
      run_step "JSON5 格式化" fmt_json5
      ;;
    sql)
      run_step "SQL 格式化" fmt_sql
      ;;
    shell)
      run_step "Shell 格式化" fmt_shell
      ;;
    markdown)
      run_step "Markdown 格式化" fmt_markdown
      ;;
    docker)
      run_step "Dockerfile 格式化" fmt_docker
      ;;
    all)
      run_step "YAML 格式化" fmt_yaml
      run_step "JSON 格式化" fmt_json
      run_step "JSON5 格式化" fmt_json5
      run_step "SQL 格式化" fmt_sql
      run_step "Shell 格式化" fmt_shell
      run_step "Markdown 格式化" fmt_markdown
      run_step "Dockerfile 格式化" fmt_docker
      ;;
    -h | --help)
      printf '用法: %s [yaml|json|json5|sql|shell|markdown|docker|all]\n' "$0"
      ;;
    *)
      printf '用法: %s [yaml|json|json5|sql|shell|markdown|docker|all]\n' "$0" >&2
      exit 2
      ;;
  esac
}

main "$@"
