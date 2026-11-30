#!/bin/sh
# GoReleaser 不能按 GOOS 过滤 release，这里从完整配置派生平台配置。
set -eu

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
  printf '用法：%s <linux|non-linux|linux-arm64|linux-amd64> <输出配置路径> [源配置路径]\n' "$0" >&2
  exit 2
fi

mode=$1
output=$2
config=${3:-.goreleaser.yaml}
case "$mode" in
  linux | non-linux | linux-arm64 | linux-amd64) ;;
  *)
    printf '不支持的平台模式：%s\n' "$mode" >&2
    exit 2
    ;;
esac

if [ ! -r "$config" ]; then
  printf '无法读取 GoReleaser 配置：%s\n' "$config" >&2
  exit 1
fi

tmp_output=$(mktemp "$(dirname -- "$output")/.goreleaser-config.XXXXXX")
trap 'rm -f "$tmp_output"' 0
trap 'exit 1' 1 2 15

awk -v mode="$mode" '
  function trim(value) {
    sub(/^[[:space:]]+/, "", value)
    sub(/[[:space:]]+$/, "", value)
    return value
  }
  function indent_of(value) {
    match(value, /^[[:space:]]*/)
    return RLENGTH
  }
  function blank_or_comment(value) {
    value = trim(value)
    return value == "" || substr(value, 1, 1) == "#"
  }
  function fail(message) {
    printf "[goreleaser-config] %s\n", message > "/dev/stderr"
    failed = 1
    exit 1
  }
  function parse_field(line, parts,    separator, key) {
    split("", parts)
    line = trim(line)
    separator = index(line, ":")
    if (separator == 0) return 0
    key = trim(substr(line, 1, separator - 1))
    if (key ~ /^".*"$/) key = substr(key, 2, length(key) - 2)
    parts["key"] = key
    parts["value"] = substr(line, separator + 1)
    return 1
  }
  function first_field_indent(line, base,    rest, spaces) {
    rest = line
    sub(/^[[:space:]]*-/, "", rest)
    if (blank_or_comment(rest)) return -1
    spaces = rest
    sub(/[^[:space:]].*$/, "", spaces)
    return base + 1 + length(spaces)
  }
  function strip_comment(value,    result, i, char, quote, previous) {
    result = ""
    quote = ""
    for (i = 1; i <= length(value); i++) {
      char = substr(value, i, 1)
      if (quote != "") {
        result = result char
        if (char == quote) quote = ""
        continue
      }
      if (char == "\"" || char == "\047") {
        quote = char
        result = result char
        continue
      }
      previous = i > 1 ? substr(value, i - 1, 1) : ""
      if (char == "#" && (i == 1 || previous ~ /[[:space:]]/)) break
      result = result char
    }
    return trim(result)
  }
  function unquote(value,    first, last) {
    value = trim(value)
    first = substr(value, 1, 1)
    last = substr(value, length(value), 1)
    if ((first == "\"" && last == "\"") || (first == "\047" && last == "\047")) {
      return substr(value, 2, length(value) - 2)
    }
    return value
  }
  function parse_scalar(value) {
    value = unquote(strip_comment(value))
    if (value == "") return ""
    if (value ~ /^[&*!]/) {
      fail("不支持在 goos/goarch 中使用 YAML 锚点、别名或标签")
    }
    return value
  }
  function append_unique(values, value) {
    if (value == "") return values
    if (index(SUBSEP values SUBSEP, SUBSEP value SUBSEP) > 0) return values
    return values == "" ? value : values SUBSEP value
  }
  function parse_values(value,    body, count, entries, i) {
    parsed_values = ""
    value = strip_comment(value)
    if (value == "") return
    if (substr(value, 1, 1) == "[") {
      if (substr(value, length(value), 1) != "]") {
        fail("不支持跨行的 goos/goarch 行内列表")
      }
      body = substr(value, 2, length(value) - 2)
      count = split(body, entries, ",")
      for (i = 1; i <= count; i++) {
        parsed_values = append_unique(parsed_values, parse_scalar(entries[i]))
      }
      return
    }
    parsed_values = append_unique(parsed_values, parse_scalar(value))
  }
  function determine_field_indent(lines, count,    i, line, indent, rest) {
    for (i = 1; i <= count; i++) {
      line = lines[i]
      if (blank_or_comment(line)) continue
      indent = indent_of(line)
      if (line ~ /^[[:space:]]*-([[:space:]]|$)/) {
        rest = line
        sub(/^[[:space:]]*-/, "", rest)
        if (blank_or_comment(rest)) continue
        return first_field_indent(line, indent)
      }
      return indent
    }
    return list_indent + 2
  }
  function find_field(lines, count, key,    i, line, indent, rest, field_indent, parts, j, candidate, candidate_indent, last) {
    found_values = ""
    found_line = 0
    found_end = 0
    found_indent = 0
    field_indent = determine_field_indent(lines, count)

    for (i = 1; i <= count; i++) {
      line = lines[i]
      if (blank_or_comment(line)) continue
      indent = indent_of(line)
      if (line ~ /^[[:space:]]*-([[:space:]]|$)/) {
        if (first_field_indent(line, indent) != field_indent) continue
        rest = line
        sub(/^[[:space:]]*-/, "", rest)
        rest = trim(rest)
      } else {
        if (indent != field_indent) continue
        rest = line
      }
      if (!parse_field(rest, parts) || parts["key"] != key) continue

      found_line = i
      found_end = i
      found_indent = field_indent
      parse_values(parts["value"])
      found_values = parsed_values
      if (trim(parts["value"]) != "") return 1

      last = i
      for (j = i + 1; j <= count; j++) {
        candidate = lines[j]
        if (blank_or_comment(candidate)) continue
        candidate_indent = indent_of(candidate)
        if (candidate ~ /^[[:space:]]*-([[:space:]]|$)/ && (candidate_indent > field_indent || candidate_indent == field_indent)) {
          rest = candidate
          sub(/^[[:space:]]*-[[:space:]]*/, "", rest)
          found_values = append_unique(found_values, parse_scalar(rest))
          last = j
          continue
        }
        break
      }
      found_end = last
      return 1
    }
    return 0
  }
  function os_allowed(value) {
    if (non_linux) return value == "darwin" || value == "windows"
    return value == "linux"
  }
  function arch_allowed(value) {
    if (selected_arch != "") return value == selected_arch
    return value == "amd64" || value == "arm64"
  }
  function filter_values(values, platform,    count, entries, i, value, result) {
    result = ""
    count = split(values, entries, SUBSEP)
    for (i = 1; i <= count; i++) {
      value = entries[i]
      if (platform == "goos" && os_allowed(value)) result = append_unique(result, value)
      if (platform == "goarch" && arch_allowed(value)) result = append_unique(result, value)
    }
    return result
  }
  function emit_values(values, indent,    count, entries, i) {
    count = split(values, entries, SUBSEP)
    for (i = 1; i <= count; i++) {
      print sprintf("%*s- %s", indent, "", entries[i])
    }
  }
  function inspect_build(    label) {
    if (find_field(item_lines, item_count, "id")) label = found_values
    else label = ""
    if (label == "") label = "#" build_index

    if (find_field(item_lines, item_count, "targets") && found_values != "") {
      fail("builds " label " 使用了 targets，不能通过 goos/goarch 筛选平台")
    }
    if (!find_field(item_lines, item_count, "goos")) {
      fail("builds " label " 缺少显式 goos，无法按原配置筛选平台")
    }
    goos_line = found_line
    goos_end = found_end
    goos_values = filter_values(found_values, "goos")
    if (goos_values == "") {
      fail("builds " label " 的原 goos 没有满足 " mode " 模式的平台")
    }

    if (!find_field(item_lines, item_count, "goarch")) {
      fail("builds " label " 缺少显式 goarch，无法按原配置筛选平台")
    }
    goarch_line = found_line
    goarch_end = found_end
    goarch_values = filter_values(found_values, "goarch")
    if (goarch_values == "") {
      fail("builds " label " 的原 goarch 没有满足 " mode " 模式的架构")
    }
    field_indent = found_indent
  }
  function emit_build(    i, line, indent, key, values, end) {
    for (i = 1; i <= item_count; i++) {
      line = item_lines[i]
      if (i == goos_line) {
        key = "goos"
        values = goos_values
        end = goos_end
      } else if (i == goarch_line) {
        key = "goarch"
        values = goarch_values
        end = goarch_end
      } else {
        print line
        continue
      }

      indent = indent_of(line)
      if (line ~ /^[[:space:]]*-([[:space:]]|$)/ && first_field_indent(line, indent) == field_indent) {
        print sprintf("%*s- %s:", list_indent, "", key)
      } else {
        print sprintf("%*s%s:", field_indent, "", key)
      }
      emit_values(values, field_indent + 2)
      i = end
    }
  }
  function finish_item() {
    if (!in_item) return
    inspect_build()
    emit_build()
    split("", item_lines)
    item_count = 0
    in_item = 0
  }
  BEGIN {
    non_linux = (mode == "non-linux")
    if (mode == "linux-arm64") selected_arch = "arm64"
    else if (mode == "linux-amd64") selected_arch = "amd64"
    else selected_arch = ""
  }
  {
    if ($0 ~ /^[^[:space:]#]/ && $0 !~ /^-([[:space:]]|$)/) {
      finish_item()
      section = $0
      sub(/:.*/, "", section)
      section = trim(section)
      in_builds = (section == "builds")
      if (in_builds) {
        saw_builds = 1
        rest = $0
        sub(/^[^:]*:/, "", rest)
        if (trim(strip_comment(rest)) != "") fail("不支持行内 builds 配置")
      }
      list_indent = -1
      in_item = 0
      print
      next
    }
    if (!in_builds) {
      print
      next
    }
    if (blank_or_comment($0) && !in_item) {
      print
      next
    }

    indent = indent_of($0)
    item_line = ($0 ~ /^[[:space:]]*-([[:space:]]|$)/)
    if (list_indent < 0 && item_line) list_indent = indent
    if (in_item && item_line && indent == list_indent) {
      finish_item()
    }
    if (!in_item) {
      if (!item_line || indent != list_indent) fail("builds 必须是缩进一致的 YAML 列表")
      in_item = 1
      build_index++
      item_count = 0
    }
    item_lines[++item_count] = $0
  }
  END {
    if (!failed) {
      finish_item()
      if (!saw_builds) fail("未找到顶层 builds 配置")
      if (build_index == 0) fail("builds 中没有可筛选的构建项")
    }
  }
' "$config" >"$tmp_output"

mv "$tmp_output" "$output"
