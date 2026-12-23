# Actions 索引

`actions/` 下每个目录是一个独立可用的 Composite Action，统一由 `dtapps/ci-templates` 仓库维护，与仓库 Git Tag 共用版本，不单独发布。

调用方式：

```yaml
- uses: dtapps/ci-templates/actions/<name>@<ref>
```

`ref` 写当前仓库实际锁定的 ci-templates 版本 Tag，不要写 `@main`。

## Action 一览

| Action      | 目录                       | 作用                                                                                        | 关键输入                                                                     | 输出                                           |
|-------------|----------------------------|---------------------------------------------------------------------------------------------|------------------------------------------------------------------------------|------------------------------------------------|
| Cache       | [cache](cache/README.md)   | 统一依赖与构建缓存（Go module / Go build / golangci-lint / pnpm / npm / pip / Wails3 Wake） | `go` `golangci-lint` `pnpm` `npm` `pip` `wails3-wake` `key-prefix` `*-files` | —                                              |
| Wails3      | [wails3](wails3/README.md) | 安装 Wails v3 CLI，按需装 `wails3-wake-cli` 并导出 `WAILS_EXP_USE_WAKE`                     | `version` `wake` `wake-cli-install-mode` `wake-cli-version`                  | `version` `path` `wake-cli` `wake-cli-version` |
| Wails（v2） | [wails](wails/README.md)   | 安装 Wails v2 CLI                                                                           | `version`                                                                    | `version` `path`                               |
| Fyne        | [fyne](fyne/README.md)     | 安装 Fyne CLI                                                                               | `version`                                                                    | `version` `path`                               |
| Gio         | [gio](gio/README.md)       | 安装 Gio 构建工具 `gogio`                                                                   | `version`                                                                    | `version` `path`                               |
| MyGo        | [mygo](mygo/README.md)     | 安装 MyGo CLI                                                                               | `version`                                                                    | `version` `path`                               |
| NSGo        | [nsgo](nsgo/README.md)     | 安装 NSGo CLI                                                                               | `version` `install-mode`                                                     | `version` `path`                               |
| Viva        | [viva](viva/README.md)     | 安装 Viva CLI                                                                               | `version` `install-mode`                                                     | `version` `path`                               |
| fnpack      | [fnpack](fnpack/README.md) | 安装飞牛 fnOS 打包工具 `fnpack`                                                             | `version`                                                                    | `version` `path`                               |

## 通用约定

- **setup 类 Action** 都有 `mode` 输入，默认 `setup`，目前只支持该值，其它值直接报错退出，为后续扩展留位。
- **版本输入** 统一为 `version`，默认 `latest`；需要可重现构建时显式写版本号。
- **安装位置**：Go 工具装到 `$(go env GOPATH)/bin`，`fnpack` 装到 `$HOME/.local/bin`，都通过 `GITHUB_PATH` 追加，后续步骤直接可用。
- **安装方式**：`install-mode` / `wake-cli-install-mode` 支持 `binary`（下载官方 Release，失败回退 `go install`）、`go-install`、`none`；只有官方确实提供预编译包的工具才提供 `binary`。
- **失败处理**：安装失败即中断，不静默跳过；只有「binary 回退 go install」是显式降级，会打印 `::warning::`。
- **脚本**：逻辑放在各自目录的 `scripts/` 下，用 POSIX sh，`action.yml` 只做输入映射与步骤编排。

## 组合示例

Wails3 Wake 项目（先装工具，再缓存，然后构建）：

```yaml
- name: Setup Wails3
  uses: dtapps/ci-templates/actions/wails3@<ref>
  with:
    wake: 'true'

- name: Cache
  uses: dtapps/ci-templates/actions/cache@<ref>

- name: Setup fnpack
  uses: dtapps/ci-templates/actions/fnpack@<ref>
```

## 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/README.md

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/README.md（Action 一览与通用约定）
- 需要哪一个 Action，再读对应的 actions/<name>/README.md 与 action.yml

执行要求：
1. uses 固定为 dtapps/ci-templates/actions/<name>@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
2. setup 类步骤放在依赖安装、检查、构建之前；cache 步骤放在依赖安装之前。
3. 需要可重现时显式写 version；默认 latest 会跟随上游最新版本。
4. 不要为 setup 类 Action 追加 Go、Node、系统图形库等环境安装步骤，各 Action 只负责自身工具。
5. 落地后列出实际接入的 Action、版本与 PATH 位置。
```
