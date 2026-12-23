# NSGo Action 实现文档

## 1. 项目定位

**Action 名称：** NSGo

**目录：** `actions/nsgo/`

**用途：** 在 GitHub Actions 里安装 NSGo CLI（`nsgo`）。只做安装与环境准备，不负责构建、打包、发布。

## 2. 技术方案

- 模块路径：`github.com/nsgo-dev/nsgo`，CLI 包为 `github.com/nsgo-dev/nsgo/cmd/nsgo`。
- 两种安装方式，由 `install-mode` 选择：
  - `binary`（默认）：从 GitHub Release 下载 `nsgo_<version>_<os>_<arch>.tar.gz`（Windows 为 `.zip`），解压后把 `nsgo`（Windows 补 `.exe`）放进 `GOPATH/bin`；下载失败自动 `::warning::` 并回退 `go install`。
  - `go-install`：`go install github.com/nsgo-dev/nsgo/cmd/nsgo@<version>`。
- 版本解析：`version` 非 `latest` 时按给定版本；`latest` 时取 `releases?per_page=1` 的第一条 tag（NSGo 当前只有 nightly 预发布，`/releases/latest` 取不到）。
- 资产名中的版本不带 `v` 前缀；`tag` 本身带 `v`。
- 安装目录统一为 `$(go env GOPATH)/bin`，通过 `GITHUB_PATH` 追加。
- 安装失败即中断，不静默跳过。

## 3. 输入参数

| 参数         | 类型   | 默认值 | 说明                                                                 |
|--------------|--------|--------|----------------------------------------------------------------------|
| mode         | string | setup  | 运行模式，目前仅支持 `setup`，其它值报错退出                         |
| version      | string | latest | `nsgo` 版本                                                          |
| install-mode | string | binary | `binary`（下载 Release 二进制，失败回退 `go install`）/ `go-install` |

## 4. 输出

| 参数    | 说明                  |
|---------|-----------------------|
| version | `nsgo` 版本输出首行   |
| path    | `nsgo` 可执行文件路径 |

## 5. 使用方式

```yaml
- name: Setup NSGo
  uses: dtapps/ci-templates/actions/nsgo@main
```

固定版本，强制源码编译：

```yaml
- name: Setup NSGo
  uses: dtapps/ci-templates/actions/nsgo@main
  with:
    version: v0.7.1-nightly.20261223
    install-mode: go-install
```

## 6. 前置条件

- Go 已安装并完成环境配置（`go-install` 与二进制校验都依赖 `go env GOPATH`）。
- 下载依赖 `curl`，解压依赖 `unzip` 或 `tar`，GitHub 托管 runner 均已具备。
- NSGo 构建产物依赖各平台原生 UI 栈，这类依赖需在工作流里自行准备。

## 7. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/nsgo/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/nsgo/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 NSGo 安装 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/nsgo/README.md（输入参数、前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/nsgo/action.yml（Action 定义，含默认值）

执行要求：
1. 步骤放在构建与打包之前；需要 Go 环境，先有 actions/setup-go。
2. uses 固定为 dtapps/ci-templates/actions/nsgo@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. install-mode 默认 binary；需要可重现的源码构建时改成 go-install。
4. 需要固定版本时写 version，默认 latest 会取最新 nightly 预发布。
5. 不要为本 Action 添加 Go 与原生 UI 依赖的安装步骤，本 Action 只装 nsgo CLI。
6. 落地后说明 nsgo 的实际版本与 PATH 位置。
```

## 8. 版本管理

Action 由 `dtapps/ci-templates` 仓库统一维护，与其它子目录 Action 共用仓库 Git Tag，不单独发布版本。
