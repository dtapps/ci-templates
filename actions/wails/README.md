# Wails（v2）Action 实现文档

## 1. 项目定位

**Action 名称：** Wails

**目录：** `actions/wails/`

**用途：** 在 GitHub Actions 里安装 Wails **v2** CLI（`wails`）。只做安装与环境准备，不负责构建、打包、发布。

v3 请使用 `actions/wails3`。

## 2. 技术方案

- `go install github.com/wailsapp/wails/v2/cmd/wails@<version>`，版本默认 `latest`。
- 二进制落到 `$(go env GOPATH)/bin`，通过 `GITHUB_PATH` 追加，后续步骤直接用 `wails`。
- 官方 Release 不带二进制资产，只提供源码安装。
- 校验只看可执行文件是否存在并取版本，安装失败直接中断。

## 3. 输入参数

| 参数    | 类型   | 默认值 | 说明                                         |
|---------|--------|--------|----------------------------------------------|
| mode    | string | setup  | 运行模式，目前仅支持 `setup`，其它值报错退出 |
| version | string | latest | `wails`（v2）版本                            |

## 4. 输出

| 参数    | 说明                   |
|---------|------------------------|
| version | `wails` 版本输出首行   |
| path    | `wails` 可执行文件路径 |

## 5. 使用方式

```yaml
- name: Setup Wails v2
  uses: dtapps/ci-templates/actions/wails@main
```

固定版本：

```yaml
- name: Setup Wails v2
  uses: dtapps/ci-templates/actions/wails@main
  with:
    version: v2.17.1
```

## 6. 前置条件

- Go 已安装并完成环境配置，本 Action 不代装 Go。
- Linux 构建需要 `libgtk-3-dev`、`libwebkit2gtk-4.0-dev` 等系统依赖；Windows 需要 NSIS / WebView2；macOS 需要 Xcode 命令行工具。这些需在工作流里自行准备。

## 7. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 Wails v2 安装 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails/README.md（输入参数、前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/wails/action.yml（Action 定义，含默认值）

执行要求：
1. 步骤放在依赖安装与构建之前；wails 依赖 Go，需先有 actions/setup-go。
2. uses 固定为 dtapps/ci-templates/actions/wails@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. 需要固定版本时写 version，默认 latest；注意这是 v2，v3 项目请改用 actions/wails3。
4. 不要为本 Action 添加 Go、NSIS、libgtk 等环境安装步骤，本 Action 只装 wails CLI。
5. 落地后说明 wails 的实际版本与 PATH 位置。
```

## 8. 版本管理

Action 由 `dtapps/ci-templates` 仓库统一维护，与其它子目录 Action 共用仓库 Git Tag，不单独发布版本。
