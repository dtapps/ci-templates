# Gio Action 实现文档

## 1. 项目定位

**Action 名称：** Gio

**目录：** `actions/gio/`

**用途：** 在 GitHub Actions 里安装 Gio 官方构建工具 `gogio`。只做安装与环境准备，不负责构建、打包、发布。

## 2. 技术方案

- `go install gioui.org/cmd/gogio@<version>`，版本默认 `latest`。
- 二进制名为 `gogio`，落到 `$(go env GOPATH)/bin`，通过 `GITHUB_PATH` 追加。
- 官方无预编译二进制，因此不提供下载模式。
- 校验只看可执行文件是否存在并取版本，安装失败直接中断。

## 3. 输入参数

| 参数    | 类型   | 默认值 | 说明                                         |
|---------|--------|--------|----------------------------------------------|
| mode    | string | setup  | 运行模式，目前仅支持 `setup`，其它值报错退出 |
| version | string | latest | `gogio` 版本                                 |

## 4. 输出

| 参数    | 说明                   |
|---------|------------------------|
| version | `gogio` 版本输出首行   |
| path    | `gogio` 可执行文件路径 |

## 5. 使用方式

```yaml
- name: Setup gogio
  uses: dtapps/ci-templates/actions/gio@main
```

固定版本：

```yaml
- name: Setup gogio
  uses: dtapps/ci-templates/actions/gio@main
  with:
    version: v0.10.3
```

## 6. 前置条件

- Go 已安装并完成环境配置，本 Action 不代装 Go。
- `gogio` 产物依赖各平台图形栈：Linux 需 X11 / Wayland 开发包，Android 需 SDK + NDK，iOS / macOS 需 Xcode。环境需在工作流里自行准备。

## 7. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/gio/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/gio/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 Gio 安装 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/gio/README.md（输入参数、前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/gio/action.yml（Action 定义，含默认值）

执行要求：
1. 步骤放在 gogio 构建之前；gogio 依赖 Go，需先有 actions/setup-go。
2. uses 固定为 dtapps/ci-templates/actions/gio@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. 需要固定版本时写 version，默认 latest。
4. 不要为本 Action 添加 Go、Android SDK/NDK、Xcode 等环境安装步骤，本 Action 只装 gogio。
5. 落地后说明 gogio 的实际版本与 PATH 位置。
```

## 8. 版本管理

Action 由 `dtapps/ci-templates` 仓库统一维护，与其它子目录 Action 共用仓库 Git Tag，不单独发布版本。
