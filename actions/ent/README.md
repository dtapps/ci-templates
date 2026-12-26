# Ent Action 实现文档

## 1. 项目定位

**Action 名称：** Ent

**目录：** `actions/ent/`

**用途：** 在 GitHub Actions 里安装 entgo.io/ent 的代码生成 CLI（`ent`）。只做安装与环境准备，不负责生成、构建、打包、发布。

## 2. 技术方案

- `go install entgo.io/ent/cmd/ent@<version>`，版本默认 `latest`。
- 二进制落到 `$(go env GOPATH)/bin`，通过 `GITHUB_PATH` 追加，后续步骤直接用 `ent`。
- 官方无预编译二进制，因此不提供下载模式。
- 校验只看可执行文件是否存在；`ent` CLI 无 `--version` 参数，实际版本从 `go version -m <path>` 的构建信息读取，安装失败直接中断。

## 3. 输入参数

| 参数            | 类型   | 默认值 | 说明                                                                               |
|-----------------|--------|--------|------------------------------------------------------------------------------------|
| mode            | string | setup  | 运行模式，目前仅支持 `setup`，其它值报错退出                                       |
| version         | string | latest | `ent` 版本（Go module 版本，如 `v0.14.6`）                                         |
| go-version-file | string | 空     | Go 模块版本文件（如 `go.mod`）；指定时从中读取 `entgo.io/ent` 版本，覆盖 `version` |

## 4. 输出

| 参数    | 说明                            |
|---------|---------------------------------|
| version | `ent` 实际安装的 Go module 版本 |
| path    | `ent` 可执行文件路径            |

## 5. 使用方式

```yaml
- name: Setup Ent
  uses: dtapps/ci-templates/actions/ent@<ref>
```

固定版本：

```yaml
- name: Setup Ent
  uses: dtapps/ci-templates/actions/ent@<ref>
  with:
    version: v0.14.6
```

与项目 `go.mod` 中的 `entgo.io/ent` 版本保持一致：

```yaml
- name: Setup Ent
  uses: dtapps/ci-templates/actions/ent@<ref>
  with:
    go-version-file: go.mod
```

## 6. 前置条件

- Go 已安装并完成环境配置，本 Action 不代装 Go。

## 7. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/ent/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/ent/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 ent 安装 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/ent/README.md（输入参数、前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/ent/action.yml（Action 定义，含默认值）

执行要求：
1. 步骤放在 ent generate 之前；ent 依赖 Go，需先有 actions/setup-go。
2. uses 固定为 dtapps/ci-templates/actions/ent@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. 需要固定版本时写 version，或指定 go-version-file 从 go.mod 同步；默认 latest。
4. 不要为本 Action 添加 Go 环境安装步骤，本 Action 只装 ent CLI。
5. 落地后说明 ent 的实际版本与 PATH 位置。
```

## 8. 版本管理

Action 由 `dtapps/ci-templates` 仓库统一维护，与其它子目录 Action 共用仓库 Git Tag，不单独发布版本。
