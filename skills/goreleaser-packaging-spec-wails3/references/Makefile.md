# Makefile 模板

复制下面整段，保存为项目根目录的 `Makefile`。recipe 行是 Tab 缩进，整段复制会原样保留。

```make
# Wails3 打包 Makefile 示例。
#
# 适配方式：
#   1. 把 <APP> 替换成项目主程序名。
#   2. 版本变量块（§3.4）原样保留：变量名、sed 规则、语义都不得改动。
#   3. 本 skill 的 scripts/ 下三个脚本都放到项目 scripts/ 下：
#      package-wails3.sh / wails3-config.sh / merge-wails3-artifacts.sh。

APP_NAME ?= <APP>
WAILS3 ?= wails3

# 本机目标平台：CI 里通常由 job 显式传入，本地默认取 go env。
GOOS ?= $(shell go env GOOS)
GOARCH ?= $(shell go env GOARCH)

# 传给 wails3 的平台变量：GOOS 与 ARCH 两个都要给。
# 注意架构的变量名是 ARCH，不是 GOARCH——wails3 的 Taskfile 只认 ARCH，
# 只传 GOARCH 会静默按宿主架构构建。
WAILS3_PLATFORM_ENV = GOOS='$(GOOS)' ARCH='$(GOARCH)'

# wails3 的产物目录与最终发布目录。
WAILS3_PACKAGE_DIR ?= bin
WAILS3_DIST_DIR ?= dist

# 合并目标要收拢的 dist 目录（CI 里由 workflow 显式传入，本地可留空）。
WAILS3_MERGE_INPUTS ?=

# 按平台裁剪后的 goreleaser 配置（由 wails3-config.sh 生成，不要提交）。
GORELEASER_WAILS3_CONFIG ?= .goreleaser.local.yaml

# ===== §3.4 版本变量块（原样复制，不要改）=====

# 版本信息（支持外部传入）：VERSION=v1.2.3 make goreleaser-wails3
# 注意：若本地存在形如 refs/tags/vX.Y.Z 的异常标签，git describe 会返回带路径前缀的
# 版本号（如 refs/tags/v0.0.32-...），此处统一剥离该前缀，避免污染产物名。
VERSION ?= $(shell v=$$(git describe --tags --always --dirty 2>/dev/null | sed 's|^refs/tags/||'); [ -n "$$v" ] && echo "$$v" || echo "dev")

# 构建时注入的版本名：流水线在 tag 创建前构建，用 GORELEASER_CURRENT_TAG 覆盖当前 tag；
# 本仓库的 tag 可能被 git describe 识别成 refs/tags/...，这里统一剥掉前缀。
GORELEASER_CURRENT_TAG = $(patsubst refs/tags/%,%,$(VERSION))

# RawVersion：去掉 tag 的 v 前缀，连字符原样保留。六种 tag 形态都在这里：
#   1.2.3 / 1.2.3-rc.1 / 1.2.3-beta.1 / 1.2.3-alpha.1 / 1.2.3-nightly.20260101 / 20260101123456
GORELEASER_RAW_VERSION = $(shell printf '%s' '$(GORELEASER_CURRENT_TAG)' | sed -E 's/^[vV]//')

# 传给 goreleaser 与 wails3 的版本变量（.Env 只认注入后的短名 RAW_VERSION）。
GORELEASER_ENV = GORELEASER_CURRENT_TAG='$(GORELEASER_CURRENT_TAG)' RAW_VERSION='$(GORELEASER_RAW_VERSION)'

# ===== 扩展点：注入参数 =====
# GORELEASER_EXTRA_ENV   以 KEY='value' 形式注入额外环境变量，同时作用于 goreleaser 与其 before hook。
# GORELEASER_EXTRA_ARGS  追加到 goreleaser 命令的 CLI 参数，如 --parallelism 4、额外 --skip。
GORELEASER_EXTRA_ENV ?=
GORELEASER_EXTRA_ARGS ?=

# ===== 打包目标 =====

.PHONY: wails3-package goreleaser-wails3 goreleaser-wails3-snapshot artifacts-merge

# 只构建 + 打安装包 + 改名，不跑 goreleaser（调试用）。
wails3-package:
	$(GORELEASER_ENV) $(WAILS3_PLATFORM_ENV) $(WAILS3) package
	$(GORELEASER_ENV) APP_NAME='$(APP_NAME)' GOOS='$(GOOS)' GOARCH='$(GOARCH)' sh scripts/package-wails3.sh

# 发布构建：先裁出本机配置，再跑 goreleaser（其 before hook 会调用 wails3 package）。
goreleaser-wails3:
	sh scripts/wails3-config.sh '$(GOOS)' '$(GOARCH)' '$(GORELEASER_WAILS3_CONFIG)'
	$(GORELEASER_ENV) $(WAILS3_PLATFORM_ENV) $(GORELEASER_EXTRA_ENV) goreleaser release --clean --skip=validate -f '$(GORELEASER_WAILS3_CONFIG)' $(GORELEASER_EXTRA_ARGS)
	$(GORELEASER_ENV) APP_NAME='$(APP_NAME)' GOOS='$(GOOS)' GOARCH='$(GOARCH)' sh scripts/package-wails3.sh

# 快照构建（无需 tag；RAW_VERSION 取不到时用 VERSION=v0.0.1 显式传入）。
goreleaser-wails3-snapshot:
	sh scripts/wails3-config.sh '$(GOOS)' '$(GOARCH)' '$(GORELEASER_WAILS3_CONFIG)'
	$(GORELEASER_ENV) $(WAILS3_PLATFORM_ENV) $(GORELEASER_EXTRA_ENV) goreleaser release --snapshot --clean --skip=validate -f '$(GORELEASER_WAILS3_CONFIG)' $(GORELEASER_EXTRA_ARGS)
	$(GORELEASER_ENV) APP_NAME='$(APP_NAME)' GOOS='$(GOOS)' GOARCH='$(GOARCH)' sh scripts/package-wails3.sh

# 合并各系统产物：收拢 + 生成 manifest.json + 重算 SHA256SUMS。
# 更新清单的版本取自 GORELEASER_ENV 注入的 RAW_VERSION；要签名或指定通道时，
# 额外给 WAILS3_UPDATER_KEY / WAILS3_UPDATER_PUBKEY / WAILS3_UPDATER_CHANNEL /
# WAILS3_UPDATER_URL_PREFIX / WAILS3_UPDATER_NOTES（都走环境变量）。
artifacts-merge:
	$(GORELEASER_ENV) sh scripts/merge-wails3-artifacts.sh -o '$(WAILS3_DIST_DIR)' $(WAILS3_MERGE_INPUTS)
```
