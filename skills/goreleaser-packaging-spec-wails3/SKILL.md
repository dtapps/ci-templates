---

name: goreleaser-packaging-spec-wails3

slug: goreleaser-packaging-spec-wails3

displayName: Wails3 + GoReleaser 打包规范

version: '1.0.0'

summary: 面向 Wails v3 桌面应用的打包产物命名、安装包整理与合并规格。

license: MIT

description: "面向 Wails v3 桌面应用，定义由 wails3 完成构建与安装包产出、GoReleaser 只做归档改名、合并脚本统一重算 SHA256SUMS 的产物契约。"

display_name: "Wails3 + GoReleaser 打包规范"

display_name_en: "Wails3 Packaging Spec"

description_zh: "定义 Wails v3 应用的主归档、安装包与统一校验清单的命名与合并规则。"

description_en: "Defines archive, installer and checksum naming for Wails v3 applications built with wails3."

---

# Wails3 + GoReleaser 打包规范

> 适用范围：本规范**仅用于 Wails v3 桌面应用**（`wails3` CLI + Taskfile 构建）。
>
> 本文档为打包产物的实现规格。任何 AI 在实现或修改打包流程前，必须先完整读取本文档，并严格遵循其中的命名、版本与校验规则。偏离即视为错误实现。

## 模板标识

本 SKILL 对应的 `goreleaser.yaml` 模板名为：**Wails3 + GoReleaser 打包规范（goreleaser-packaging-spec-wails3）**。项目落地时必须在配置头部注释原样保留该名字，格式为 `displayName（name/slug）`；不得省略，否则后续无法追溯原始模板。

## 附带资源

以下文件是**可直接套用的模板**，用前按项目替换 `<APP>` 即可。

- `references/goreleaser.yaml`：GoReleaser 配置模板，落地到项目时文件名固定为 `.goreleaser.yaml`，用 `goreleaser release -f .goreleaser.yaml` 调用。含 `before.hooks` 调 `wails3 package`、6 条 `meta` 归档、`SHA256SUMS` 校验；不编译、不打 `nfpms`。替换 `<APP>` 后即可用。
- `references/Makefile.md`：Makefile 模板，开头一段即完整文件，整段复制成项目根目录的 `Makefile` 即可用；含版本变量块与 `wails3-package` / `goreleaser-wails3` / `artifacts-merge` 目标。替换 `APP_NAME` 后即可用。
- `scripts/package-wails3.sh`：把 `wails3 package` 的安装包改名到 §4.2 的契约名；放到项目的 `scripts/` 下，由 `wails3-package` 目标调用。必填 `APP_NAME`，其余（`WAILS3_PACKAGE_DIR` / `WAILS3_DIST_DIR` / `GOOS` / `GOARCH`）有默认值。
- `scripts/wails3-config.sh`：按归档 `id` 的 `<os>-<arch>` 后缀裁出单平台配置；放到项目的 `scripts/` 下，由 `goreleaser-wails3` 目标在跑 GoReleaser 之前调用。
- `scripts/merge-wails3-artifacts.sh`：合并各系统的 `dist/`、生成更新清单 `manifest.json` 并重算 `SHA256SUMS`；放到项目的 `scripts/` 下，由 `artifacts-merge` 目标调用。
- 以上文件需保持口径一致：归档与安装包的文件名版本都只来自 `GORELEASER_RAW_VERSION`；产物前缀与 `APP_NAME` 一致；更新清单与最终校验清单只在合并阶段统一生成。

## 1. 范围与约束

1.1 本规范定义 Wails v3 应用的产物命名、安装包整理与校验要求，作为对外契约。

1.2 **构建与打包由 `wails3` 完成**：`wails3 package`（只要归档不要安装包时为 `wails3 build`）挂在 GoReleaser 的 `before.hooks` 上执行。GoReleaser 不得编译 Go 代码，也不得使用 `nfpms`。

1.3 GoReleaser 的职责只有三件：把 `bin/` 下的产物收进契约命名的归档、生成 `SHA256SUMS`、输出到 `dist/`。

1.4 安装包的改名、更新清单 `manifest.json` 与最终校验清单，由 `scripts/package-wails3.sh` 与 `scripts/merge-wails3-artifacts.sh` 完成。

1.5 命名模板与校验要求属于契约内容，不得调整。

1.6 产物数量是**派生值**：由本次发布的 (os, arch) 组合与 wails3 实际产出的安装包格式取积得出，不同发布之间可以不同。只有命名模板恒定。未声明的平台或格式不产出产物，也不构成产物缺失。

1.7 文档中不出现具体产品名：`<APP>` 表示应用名，实现时由项目名替换。

## 2. 平台矩阵

2.1 平台以 (OS, Arch) 组合标识，完整矩阵共 6 个组合：

| OS      | Arch         | 可产出的产物                                              |
|---------|--------------|-----------------------------------------------------------|
| linux   | amd64, arm64 | 主归档、AppImage / deb / rpm / Arch 包（`.pkg.tar.zst`）  |
| darwin  | amd64, arm64 | 主归档、`.app`（主归档内容）、dmg（需额外任务）           |
| windows | amd64, arm64 | 主归档、NSIS 安装包（默认）/ MSIX 安装包（`FORMAT=msix`） |

2.2 一次发布声明平台集合 P（P ⊆ 完整矩阵），产物只在 P 上生成。

2.3 Wails v3 的 GUI 构建依赖 CGO：linux 需要 GTK/WebKitGTK 运行库，darwin 需要 Xcode 工具链，windows 需要原生构建环境。**默认按平台原生构建**；跨平台构建必须走 Docker，不在本规范的默认路径内。因此 CI 通常按 OS 拆 job，各自只产出本平台的产物。

2.4 未纳入本次发布的平台或格式，不产出产物，也不构成产物缺失。

2.5 移动端不在本规范范围：iOS 的 `.ipa`（`ios:package:ipa`）与 Android 的 `.apk` / `.aab`（`android:package` 与 Gradle 打包任务）由 wails3 的移动端任务产出，不进入桌面发布目录。

## 3. 版本规则

### 3.1 版本形态

发布 tag 一律带 `v` 前缀，后接下列任一形态：

| 形态     | 示例 tag                  | 说明                                             |
|----------|---------------------------|--------------------------------------------------|
| 正式版   | `v1.2.3`                  | 形如 `X.Y.Z`                                     |
| RC       | `v1.2.3-rc.1`             | 预发布，序号从 1 开始                            |
| Beta     | `v1.2.3-beta.1`           | 预发布，序号从 1 开始                            |
| Alpha    | `v1.2.3-alpha.1`          | 预发布，序号从 1 开始                            |
| nightly  | `v1.2.3-nightly.20260101` | 预发布段的日期固定为 `YYYYMMDD`                  |
| 时间戳版 | `v20260101123456`         | 未提供版本号时生成，`YYYYMMDDHHMMSS`，按本地时区 |

产物文件名一律去掉 `v` 前缀；`v` 只出现在 tag 上。

### 3.2 版本写法：只有一种

Wails v3 的 deb / rpm / Arch 包由 wails3 内置的 nfpm 生成，但文件名是裸名、不含版本，版本只写在包内元数据里；因此不存在 deb / rpm 各自分叉的文件名版本规则：

- **RawVersion**：tag 去掉 `v` 的原始串，连字符保留，如 `1.2.3`、`1.2.3-rc.1`、`20260101123456`。
- 主归档与安装包的文件名全部使用同一个 `RawVersion`，不做任何替换。
- 包内版本来自 `build/config.yml` 的 `info.version`，必须由项目在构建前对齐 tag（见 §3.4）。

### 3.3 各形态的取值

| 形态     | tag                       | RawVersion               | 文件名里的版本           |
|----------|---------------------------|--------------------------|--------------------------|
| 正式版   | `v1.2.3`                  | `1.2.3`                  | `1.2.3`                  |
| RC       | `v1.2.3-rc.1`             | `1.2.3-rc.1`             | `1.2.3-rc.1`             |
| Beta     | `v1.2.3-beta.1`           | `1.2.3-beta.1`           | `1.2.3-beta.1`           |
| Alpha    | `v1.2.3-alpha.1`          | `1.2.3-alpha.1`          | `1.2.3-alpha.1`          |
| nightly  | `v1.2.3-nightly.20260101` | `1.2.3-nightly.20260101` | `1.2.3-nightly.20260101` |
| 时间戳版 | `v20260101123456`         | `20260101123456`         | `20260101123456`         |

注意：debian / rpm 的包内版本规则由 wails3 的打包配置决定，本规范只管文件名。

### 3.4 实现要求：版本变量必须复制

版本串只允许有一份定义。实现方必须在自己的 Makefile 里**原样复制**下面的变量块（变量名、sed 规则、语义都不得改动），其余位置只读取变量：

```make
# 版本信息（支持外部传入）
# 注意：若本地存在形如 refs/tags/vX.Y.Z 的异常标签，git describe 会返回带路径前缀的
# 版本号（如 refs/tags/v0.0.32-...），此处统一剥离该前缀，避免污染产物名。
VERSION ?= $(shell v=$$(git describe --tags --always --dirty 2>/dev/null | sed 's|^refs/tags/||'); [ -n "$$v" ] && echo "$$v" || echo "dev")

# 构建时注入的版本名：流水线在 tag 创建前构建，用 GORELEASER_CURRENT_TAG 覆盖当前 tag。
GORELEASER_CURRENT_TAG = $(patsubst refs/tags/%,%,$(VERSION))

# RawVersion：去掉 tag 的 v 前缀，连字符原样保留。六种 tag 形态都在这里：
#   1.2.3 / 1.2.3-rc.1 / 1.2.3-beta.1 / 1.2.3-alpha.1 / 1.2.3-nightly.20260101 / 20260101123456
GORELEASER_RAW_VERSION = $(shell printf '%s' '$(GORELEASER_CURRENT_TAG)' | sed -E 's/^[vV]//')

# 传给 goreleaser 与 wails3 的版本变量。
GORELEASER_ENV = GORELEASER_CURRENT_TAG='$(GORELEASER_CURRENT_TAG)' RAW_VERSION='$(GORELEASER_RAW_VERSION)'
```

使用要求：

- 上面整段都要复制。`VERSION` 支持外部传入（`VERSION=v1.2.3 make ...`），流水线在 tag 创建前就靠它构建；未传入时回退 `git describe`。
- 以命令前缀方式传递：`$(GORELEASER_ENV) goreleaser release -f .goreleaser.yaml ...`，不要 `export`。
- `.Env` 取的是**环境变量名**，不是 make 变量名：`GORELEASER_RAW_VERSION` 经 `GORELEASER_ENV` 注入后叫 `RAW_VERSION`，模板里必须写 `{{ .Env.RAW_VERSION }}`，写错会在渲染时报 `map has no entry for key`。
- wails3 的包内版本必须与 tag 对齐：把 `build/config.yml` 的 `info.version` 改成 `RawVersion`（不带 `v`），再跑 `wails3 task common:update:build-assets`。该任务会把它写进 `build/linux/nfpm/nfpm.yaml`、`build/darwin/Info.plist`、`build/windows/info.json`；只改 `config.yml` 不跑任务，这三个文件还是旧版本（`wails3 init` 生成的项目里它们默认是 `0.1.0`，和 `config.yml` 的 `0.0.1` 都不一致）。

## 4. 产物清单

条目的数量随本次声明变化，下列为「完整矩阵 + wails3 全格式」的形态，`{amd64,arm64}` 表示两个架构各产出一份。

### 4.1 主归档（6 项）

由 GoReleaser 的 `meta` 归档产出，每条归档内部**只有一个顶层条目**：

| 产物       | 系统    | 文件名模板                                      | 归档内顶层条目 |
|------------|---------|-------------------------------------------------|----------------|
| 主程序归档 | linux   | `<APP>-<RawVersion>-linux-{amd64,arm64}.tar.gz` | `<APP>`        |
| 主程序归档 | darwin  | `<APP>-<RawVersion>-darwin-{amd64,arm64}.zip`   | `<APP>.app`    |
| 主程序归档 | windows | `<APP>-<RawVersion>-windows-{amd64,arm64}.zip`  | `<APP>.exe`    |

「单顶层条目」是硬约束：Wails v3 的 updater 只接受这种形状的归档，多条目会被拒绝。

每条归档的 `id` 固定为 `<APP>-<os>-<arch>`，`scripts/wails3-config.sh` 靠这个后缀裁出本机条目；条目之间不要写注释（会被算进上一条）。

归档名 `<APP>-<RawVersion>-<os>-<arch>.<ext>` 本身就是 updater 的选取依据：`github` provider 按文件名里的 `GOOS` / `GOARCH` 子串匹配，`wails3 updater manifest` 也按 `<app>-<version>-<os>-<arch>` 推断平台与架构。

### 4.2 安装包（格式随 wails3 实际产出）

`wails3 package` 产出的安装包全部是裸名（不带版本、不带架构），由 `scripts/package-wails3.sh` 改名到下列契约名：

| 系统    | wails3 产出（`bin/` 下）     | 扩展名         | 契约文件名                                    |
|---------|------------------------------|----------------|-----------------------------------------------|
| linux   | `<APP>.AppImage`             | `.AppImage`    | `<APP>-<RawVersion>-linux-<arch>.AppImage`    |
| linux   | `<APP>.deb`                  | `.deb`         | `<APP>-<RawVersion>-linux-<arch>.deb`         |
| linux   | `<APP>.rpm`                  | `.rpm`         | `<APP>-<RawVersion>-linux-<arch>.rpm`         |
| linux   | `<APP>.pkg.tar.zst`          | `.pkg.tar.zst` | `<APP>-<RawVersion>-linux-<arch>.pkg.tar.zst` |
| darwin  | `<APP>.dmg`                  | `.dmg`         | `<APP>-<RawVersion>-darwin-<arch>.dmg`        |
| windows | `<APP>-<arch>-installer.exe` | `.exe`         | `<APP>-<RawVersion>-windows-<arch>.exe`       |
| windows | `<APP>-<arch>.msix`          | `.msix`        | `<APP>-<RawVersion>-windows-<arch>.msix`      |

- `wails3 package GOOS=linux` 固定跑四个任务：`create:appimage`、`create:deb`、`create:rpm`、`create:aur`。`create:aur` 名字叫 AUR，实际执行 `wails3 tool package -format archlinux`，产出的是 pacman 能直接安装的二进制包 `<APP>.pkg.tar.zst`（不是 PKGBUILD）。
- deb / rpm / Arch 三个 nfpm 包的文件名都是 `<APP>.<ext>`，版本、架构、依赖写在包内元数据里（`.PKGINFO`、control），包内版本形如 `<RawVersion>-1`（`-1` 来自 `nfpm.yaml` 的 `release`）；文件名层面的版本由本脚本补上。
- `wails3 package GOOS=darwin` 只产出 `bin/<APP>.app`（目录，同目录还有 `<APP>` 二进制，两者都不改名）；`.dmg` 需要额外执行 `wails3 task darwin:package:dmg`，产出 `<APP>.dmg`，没执行就不产出，也不算缺失。
- `wails3 package GOOS=windows` 默认走 NSIS（`makensis`），产出 `<APP>-<arch>-installer.exe`；加 `FORMAT=msix` 改走 `wails3 tool msix`，产出 `<APP>-<arch>.msix`。两者由 `FORMAT` 二选一，不会同时产出；MSIX 需要 Windows 主机与 `wails3 task install:msix:tools` 装的工具链。
- wails3 没有产出的格式不补占位文件。
- 安装包不做二次归档，原样进入 `dist/`。
- 用 updater 的 `github` provider 时注意：它默认按文件名里的 `GOOS` / `GOARCH` 子串挑资产，安装包（如 `.deb`、`.exe`、`.msix`）同样命中；同时发布安装包时请改用 manifest（`endpoint`）provider，或在应用里配置 `github.Config.AssetMatcher`。

### 4.3 更新清单（`manifest.json`）

```
manifest.json
```

由合并脚本调用 `wails3 updater manifest` 生成，供 updater 的 `endpoint` provider 读取：

- 只收录 `.zip` / `.tar.gz` / `.tgz`，即 §4.1 的主归档。安装包（AppImage / deb / rpm / Arch / dmg / NSIS / MSIX）不在收录范围内：updater 装不了它们，进了清单会被选中后失败。
- 版本号取 `RawVersion`：`RAW_VERSION` 或 `--version` 二者之一，脚本用 `-version` 传给 `wails3`；两者都没有时跳过清单生成，`--no-manifest` 可显式跳过。版本号必须是 semver（形如 `1.2.3`、`1.2.3-rc.1`），`dev` 之类会直接报错——本地没有可用 tag 时用 `VERSION=vX.Y.Z make artifacts-merge` 显式传入。
- 可选参数通过环境变量传入：`WAILS3_UPDATER_CHANNEL`（→ `-channel`）、`WAILS3_UPDATER_URL_PREFIX`（→ `-url-prefix`）、`WAILS3_UPDATER_NOTES`（→ `-notes-file`）。
- 签名可选：`WAILS3_UPDATER_KEY` 指向 ed25519 私钥时生成带签名的清单；验签公钥取 `WAILS3_UPDATER_PUBKEY`，未设置时回退 `<KEY>.pub`。
- 生成后脚本立即执行 `wails3 updater verify` 自校验（有公钥则验签，否则校验摘要），失败即中止，不在输出目录留下半成品。

### 4.4 校验文件

```
SHA256SUMS
```

必须覆盖本次发布写入 `dist/` 的**全部**文件（主归档、安装包、`manifest.json`），由合并脚本在最后一个步骤统一重算；它同时可以作为 updater `github` provider 的 `ChecksumAsset`。

目录内的生成顺序固定为：安装包 → `manifest.json` → `SHA256SUMS`，后者始终最后写。

## 5. 分系统构建与合并

标准流程分三步，前两步在各自系统的 CI job 内执行，第三步在合并 job 执行：

1. **构建与打包**：先把 `build/config.yml` 的 `info.version` 对齐 tag 并跑 `wails3 task common:update:build-assets`（见 §3.4），再执行 `wails3 package`（由 `before.hooks` 触发），产物落在 `bin/`。
2. **归档与改名**：

```sh
sh scripts/wails3-config.sh "$(go env GOOS)" "$(go env GOARCH)" .goreleaser.local.yaml
$(GORELEASER_ENV) GOOS=... ARCH=... goreleaser release --clean -f .goreleaser.local.yaml
$(GORELEASER_ENV) APP_NAME=<APP> GOOS=... GOARCH=... sh scripts/package-wails3.sh
```
- `wails3-config.sh` 按归档 `id` 的 `<os>-<arch>` 后缀裁出本机需要的归档条目；完整配置直接跑会因其它平台的 `bin/` 不存在而失败。
- 架构变量对 wails3 是 `ARCH`，不是 `GOARCH`：`wails3 package` 由 GoReleaser 的 `before.hooks` 调用并继承环境，所以 `GOOS` / `ARCH` 必须一起传给它，否则 wails3 会按宿主架构构建（arm64 job 静默产出 amd64）。改名脚本仍然读 `GOARCH`。
- 每个系统把自己的 `dist/` 上传为 CI artifact。
3. **合并与统一**：

   ```sh
   RAW_VERSION=<RawVersion> sh scripts/merge-wails3-artifacts.sh -o dist-final <各系统 dist 目录...>
   ```
   - 平铺收拢、同名同 sha256 去重、同名不同 sha256 报错；
   - 丢弃各目录自带的 `SHA256SUMS`、`manifest.json`，以及 GoReleaser 写进 `dist/` 的 `artifacts.json` / `metadata.json` / `config.yaml`；
   - 有版本号时生成 `manifest.json`（只收主归档，见 §4.3）并立即用 `wails3 updater verify` 自校验；
   - 重算并自校验 `SHA256SUMS`，`manifest.json` 也在收录范围内；
   - `--expect <清单文件>` 可按声明的产物名集合核对（不含 `manifest.json` 与 `SHA256SUMS`）；
   - 等价写法：`VERSION=v1.2.3 make artifacts-merge WAILS3_MERGE_INPUTS="<各系统 dist 目录...>" WAILS3_DIST_DIR=dist-final`（`RAW_VERSION` 由 `GORELEASER_ENV` 自动注入）。

## 6. 完整性校验

- `SHA256SUMS` 必须产出，且必须覆盖最终 `dist/` 里的全部文件（主归档、安装包与 `manifest.json`）。
- 有版本号时 `manifest.json` 必须产出，并列出本次发布的**全部**主归档（`.zip` / `.tar.gz` / `.tgz`）；漏一个更新端就取不到该平台。安装包不得出现在清单里。
- `manifest.json` 自身不在清单的产物列表内，但由 `SHA256SUMS` 覆盖；验签只能靠 `SHA256SUMS` 保证清单没被替换。
- 判定发布是否完整，以本次声明的平台集合 P 与 wails3 实际产出的安装包格式为基准，不以完整矩阵为基准。
- 签名文件（若有）独立于产物计数，不计入总数。
