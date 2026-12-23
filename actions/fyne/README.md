# Fyne Action 实现文档

## 1. 项目定位

**Action 名称：** Fyne

**目录：** `actions/fyne/`

**用途：** 在 GitHub Actions 里安装 Fyne CLI（`fyne`）。只做安装与环境准备，不负责构建、打包、发布。

## 2. 技术方案

- `go install fyne.io/tools/cmd/fyne@<version>`，版本默认 `latest`。
- 二进制落到 `$(go env GOPATH)/bin`，通过 `GITHUB_PATH` 追加，后续步骤直接用 `fyne`。
- 官方无预编译二进制，因此不提供下载模式。
- 校验只看可执行文件是否存在并取版本，安装失败直接中断。

## 3. 输入参数

| 参数    | 类型   | 默认值 | 说明                                         |
|---------|--------|--------|----------------------------------------------|
| mode    | string | setup  | 运行模式，目前仅支持 `setup`，其它值报错退出 |
| version | string | latest | `fyne` 版本                                  |

## 4. 输出

| 参数    | 说明                  |
|---------|-----------------------|
| version | `fyne` 版本输出首行   |
| path    | `fyne` 可执行文件路径 |

## 5. 使用方式

```yaml
- name: Setup Fyne
  uses: dtapps/ci-templates/actions/fyne@main
```

固定版本：

```yaml
- name: Setup Fyne
  uses: dtapps/ci-templates/actions/fyne@main
  with:
    version: v1.6.2
```

## 6. 前置条件

- Go 已安装并完成环境配置，本 Action 不代装 Go。
- `fyne package` 依赖 CGO 与系统图形库（Linux 需 X11 / GL / xkbcommon 等），这类依赖需在工作流里自行准备。

## 7. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fyne/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fyne/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 Fyne 安装 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fyne/README.md（输入参数、前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fyne/action.yml（Action 定义，含默认值）

执行要求：
1. 步骤放在构建与打包之前；fyne 依赖 Go，需先有 actions/setup-go。
2. uses 固定为 dtapps/ci-templates/actions/fyne@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. 需要固定版本时写 version，默认 latest。
4. 不要为本 Action 添加 Go 与系统图形库的安装步骤，本 Action 只装 fyne CLI。
5. 落地后说明 fyne 的实际版本与 PATH 位置。
```

## 8. 版本管理

Action 由 `dtapps/ci-templates` 仓库统一维护，与其它子目录 Action 共用仓库 Git Tag，不单独发布版本。
