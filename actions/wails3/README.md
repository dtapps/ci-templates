# Wails3 Action 实现文档

## 1. 项目定位

**Action 名称：** Wails3

**目录：** `actions/wails3/`

**用途：** 在 GitHub Actions 里安装 Wails v3 CLI（`wails3`），按需导出 Wake 构建环境变量并安装 `wails3-wake-cli`。

只做安装与环境准备，不负责构建、打包、发布。

## 2. 目录结构

```
actions/wails3/
├── action.yml                 # 只做输入映射与步骤编排
├── README.md
└── scripts/
    ├── common.sh              # 平台映射、下载、解包、安装
    ├── install-wails3.sh      # 安装 wails3
    └── install-wake-cli.sh    # 安装 wails3-wake-cli
```

`action.yml` 用 `shell: sh` 调用 `$GITHUB_ACTION_PATH/scripts/*.sh`，脚本是 POSIX sh，可直接在本地复用。

## 3. 安装内容

| 内容               | 说明                                | 默认状态 |
|--------------------|-------------------------------------|----------|
| wails3             | Wails v3 CLI，源码编译              | 安装     |
| WAILS_EXP_USE_WAKE | Wake 构建开关，写入 `GITHUB_ENV`    | 不导出   |
| wails3-wake-cli    | Wake 专用工具，默认下载官方预编译包 | 安装     |

## 4. 技术方案

- wails3 通过 `go install github.com/wailsapp/wails/v3/cmd/wails3@<version>` 安装，版本留空取 `latest`。
  - 官方 Release（v3.1.0 / v3.0.0 / nightly）实测不带任何二进制资产，所以只做源码安装，不提供二进制选项。
- wails3-wake-cli 由 `wake-cli-install-mode` 输入选择：
  - `binary`（默认）：从 CNB Release 下载预编译包，Linux 为 `tar.gz`，macOS / Windows 为 `zip`，解压后把 `wails3-wake-cli`（Windows 补 `.exe`）放进 `GOPATH/bin`。
  - `go-install`：`go install cnb.cool/dtapp/wails3-wake/cmd/wails3-wake-cli@<version>`。
  - `none`：不处理，适合不需要 Wake 的项目。
- wails3-wake-cli 下载地址模板：`https://cnb.cool/dtapp/wails3-wake/-/releases/download/<tag>/wails3-wake-cli-<version>-<platform>.<ext>`。
- 版本留空时，从 `https://cnb.cool/dtapp/wails3-wake/-/releases/latest` 的重定向地址取 `<tag>`，解析不到则报错提示显式指定版本。
- 平台映射按 `runner.os` / `runner.arch`：`linux-{amd64,arm64,arm,386}`、`darwin-{amd64,arm64}`、`windows-{amd64,arm64,386}`，Linux 包为 `tar.gz`，其余为 `zip`。
- 安装目录统一为 `$(go env GOPATH)/bin`，通过 `GITHUB_PATH` 追加，后续步骤直接可用。
- 校验只看可执行文件是否存在并取版本，不依赖无参调用的退出码。
- 安装失败即中断，不静默跳过。

## 5. 输入参数

| 参数                  | 类型    | 默认值 | 说明                                                         |
|-----------------------|---------|--------|--------------------------------------------------------------|
| mode                  | string  | setup  | 运行模式，目前仅支持 `setup`，其它值直接报错退出             |
| version               | string  | latest | `wails3` 版本                                                |
| wake                  | boolean | false  | 是否导出 `WAILS_EXP_USE_WAKE=1`                              |
| wake-cli-install-mode | string  | binary | `wails3-wake-cli` 安装方式：`binary` / `go-install` / `none` |
| wake-cli-version      | string  | latest | `wails3-wake-cli` 版本                                       |

## 6. 输出

| 参数             | 说明                                                        |
|------------------|-------------------------------------------------------------|
| version          | `wails3` 版本输出首行，取不到时为 `unknown`                 |
| path             | `wails3` 可执行文件绝对路径                                 |
| wake-cli-version | `wails3-wake-cli` 实际安装版本（含 `v` 前缀），未安装时为空 |
| wake-cli         | `wails3-wake-cli` 可执行文件绝对路径，未安装时为空          |

## 7. 使用方式

### 普通 Wails3 项目

```yaml
- name: Setup Wails3
  uses: dtapps/ci-templates/actions/wails3@main
```

### Wails3 Wake 项目（默认行为）

```yaml
- name: Setup Wails3
  uses: dtapps/ci-templates/actions/wails3@main
  with:
    wake: 'true'
```

### 固定版本，wake-cli 源码编译

```yaml
- name: Setup Wails3
  uses: dtapps/ci-templates/actions/wails3@main
  with:
    wake: 'true'
    wake-cli-install-mode: go-install
    version: v3.1.0
    wake-cli-version: v1.0.3
```

## 8. 前置条件

- Go 已安装并完成环境配置，本 Action 不代装 Go；`go-install` 回退与 `go-install` 模式都依赖它。
- Wake 构建需要项目根存在 `wails.yaml`，并且 `WAILS_EXP_USE_WAKE=1`（`wake: true` 已代为导出）。
- 下载依赖 `curl`，解压依赖 `unzip` 或 `tar`，GitHub 托管 runner 均已具备。
- 不安装 Node / npm、NSIS、`libgtk-3` / `libwebkit2gtk` 等系统依赖，这类环境需在工作流里自行准备。

## 9. 与其它 Action / 规范的关系

- `actions/cache` 判定 Wake 缓存时优先使用 `go tool wails3-wake-cli`，不可用时回退 PATH 中的 `wails3-wake-cli`；本 Action 安装的二进制正好落在 PATH 里，被回退逻辑识别。
- 若项目已经把 `wails3-wake-cli` 写进 `go.mod` 的 tool 指令，可以设 `wake-cli-install-mode: none`，由项目自身用 `go tool` 提供。

## 10. 版本管理

Action 由 `dtapps/ci-templates` 仓库统一维护，与其它子目录 Action 共用仓库 Git Tag，不单独发布版本。

```yaml
uses: dtapps/ci-templates/actions/wails3@main
```

## 11. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails3/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails3/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 Wails3 安装 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails3/README.md（输入参数、平台映射、前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails3/action.yml（Action 定义，含默认值）

执行要求：
1. 步骤放在依赖安装与构建之前；wails3 依赖 Go，需先有 actions/setup-go。
2. uses 固定为 dtapps/ci-templates/actions/wails3@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. Wake 项目设 wake: 'true' 以导出 WAILS_EXP_USE_WAKE=1；wake-cli-install-mode 按需选 binary（默认）/ go-install / none。
4. 需要固定版本时写 version 与 wake-cli-version，默认均为 latest。
5. 不要为本 Action 添加 Go、Node、NSIS、libgtk 等环境安装步骤。
6. 落地后说明：wails3 与 wails3-wake-cli 的实际版本，以及二者在 PATH 中的位置。
```
