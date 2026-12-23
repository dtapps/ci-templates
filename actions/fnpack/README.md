# fnpack Action 实现文档

## 1. 项目定位

**Action 名称：** fnpack

**目录：** `actions/fnpack/`

**用途：** 在 GitHub Actions 里安装飞牛 fnOS 应用打包工具 `fnpack`。

只做安装与环境准备，不负责创建项目、打包或签名。

## 2. 目录结构

```
actions/fnpack/
├── action.yml                 # 只做输入映射与步骤编排
├── README.md
└── scripts/
    ├── common.sh              # 平台映射、下载、安装
    └── install-fnpack.sh      # 安装 fnpack
```

`action.yml` 用 `shell: sh` 调用 `$GITHUB_ACTION_PATH/scripts/*.sh`，脚本是 POSIX sh，可直接在本地复用。

## 3. 技术方案

- 官方下载地址：`https://static2.fnnas.com/fnpack/fnpack-<version>-<platform>`，直接是单个可执行文件，不解压。
- 平台映射按 `runner.os` / `runner.arch`：

| runner            | platform        | 说明                                          |
|-------------------|-----------------|-----------------------------------------------|
| Linux X64         | `linux-amd64`   |                                               |
| Linux ARM64 / ARM | `linux-arm`     | 官方只提供 `linux-arm` 包                     |
| macOS X64         | `darwin-amd64`  |                                               |
| macOS ARM64       | `darwin-arm64`  |                                               |
| Windows X64       | `windows-amd64` | 官方文件无 `.exe` 后缀，落地存为 `fnpack.exe` |

- 安装目录：`$HOME/.local/bin`，通过 `GITHUB_PATH` 追加，后续步骤直接 `fnpack` 可用；不依赖 Go。
- 校验：执行 `fnpack --help`，退出码非 0 视为该平台包不兼容或被执行策略拦截，直接中断并给出明确错误。
- 安装失败即中断，不静默跳过。

## 4. 输入参数

| 参数    | 类型   | 默认值 | 说明                                             |
|---------|--------|--------|--------------------------------------------------|
| mode    | string | setup  | 运行模式，目前仅支持 `setup`，其它值直接报错退出 |
| version | string | 1.3.4  | fnpack 版本，官方当前只提供 1.3.4 的下载包       |

## 5. 输出

| 参数    | 说明                      |
|---------|---------------------------|
| version | 安装的 fnpack 版本        |
| path    | fnpack 可执行文件绝对路径 |

## 6. 使用方式

### 默认安装

```yaml
- name: Setup fnpack
  uses: dtapps/ci-templates/actions/fnpack@main
```

### 指定版本

```yaml
- name: Setup fnpack
  uses: dtapps/ci-templates/actions/fnpack@main
  with:
    version: '1.3.4'
```

### 后续打包（示例）

```yaml
- name: Setup fnpack
  uses: dtapps/ci-templates/actions/fnpack@main

- name: Build fpk
  run: fnpack build --directory fpkg
```

## 7. 前置条件

- 无需 Go 环境，Runner 自带 `curl` 即可。
- `fnpack build` 要求项目具备 `manifest`、`config/privilege`、`config/resource`、`ICON.PNG`、`ICON_256.PNG`、`app/`、`cmd/`、`wizard/` 等结构，缺失时由 fnpack 自行报错。
- 带签名打包需提前准备开发者私钥与证书，可用 `fnpack cert import -key ./developer.key -crt ./developer.crt` 导入，或 `fnpack build --key ./developer.key --cert ./developer.crt` 直接指定；本地调试可用 `--nosign`，无签名包不能上架。

## 8. 与其它规范的关系

- `skills/goreleaser-packaging-spec-*-with-fpk` 附带的 `scripts/package-fpk.sh` 依赖 PATH 中的 `fnpack`，由本 Action 提供。
- fnpack 只接受 `x.y.z[-整数]` 形式的版本，预发布版本换算规则见对应 fpk 打包规范，本 Action 不参与版本换算。

## 9. 版本管理

Action 由 `dtapps/ci-templates` 仓库统一维护，与其它子目录 Action 共用仓库 Git Tag，不单独发布版本。

```yaml
uses: dtapps/ci-templates/actions/fnpack@main
```

## 10. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fnpack/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fnpack/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 fnpack 安装 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fnpack/README.md（平台映射、输入参数、打包前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/fnpack/action.yml（Action 定义，含默认值）

执行要求：
1. 步骤放在 fpk 打包之前，必须在目标架构的 Linux runner 上执行（官方只提供 linux-amd64 与 linux-arm 包）。
2. uses 固定为 dtapps/ci-templates/actions/fnpack@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. fnpack 不依赖 Go，不要为本 Action 添加 setup-go。
4. 版本默认 1.3.4，需要固定时写 version。
5. 打包阶段用 fnpack build --directory <fpkg 目录>；带签名用 --key / --cert 或提前 fnpack cert import，本地调试可用 --nosign。
6. 落地后说明：fpkg 目录中 manifest、config/privilege、config/resource、ICON.PNG、ICON_256.PNG、app/、cmd/、wizard/ 是否齐全。
```
