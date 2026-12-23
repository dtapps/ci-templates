# Cache Action 实现文档

## 1. 项目定位

**Action 名称：** Cache

**目录：** `actions/cache/`

**用途：** 统一管理 GitHub Actions 工作流中的依赖缓存和构建缓存，减少各项目重复编写缓存配置。

基于官方 `actions/cache` 实现，不重新开发缓存机制，只负责缓存目录获取、缓存策略和缓存配置的统一管理。

缓存目录获取、Key 前缀与开关设计与 `skills/workflow-cache-spec`（工作流缓存规范）保持一致。

## 2. 支持的缓存类型

| 缓存名称              | 缓存内容               | 默认状态 |
|-----------------------|------------------------|----------|
| Go Modules            | Go 模块下载目录        | 启用     |
| Go Build              | Go 编译缓存            | 启用     |
| golangci-lint         | golangci-lint 分析缓存 | 启用     |
| pnpm                  | pnpm Store             | 启用     |
| npm                   | npm Cache              | 启用     |
| Python pip            | pip 下载缓存           | 启用     |
| Wails3 Wake Project   | Wake 项目工作区缓存    | 启用     |
| Wails3 Wake Artifacts | Wake 构建产物缓存      | 启用     |

## 3. 技术方案

- 使用 GitHub Composite Action。
- 使用官方 `actions/cache@v6`。
- 使用 `go env` 获取 Go 缓存目录（`GOPATH` 与 `GOCACHE`）。
- 使用 `pnpm config get store-dir` 获取 pnpm 缓存目录，未配置（返回 `undefined` 或空）时回退 `pnpm store path`。
- Docker / 容器 CI 不配置 `store-dir`，保持默认全局 store（`$HOME/.local/share/pnpm/store`）：容器内 HOME 稳定且单文件系统，默认位置即最优；`pnpm store path` 会返回实际使用的值。
- 使用 `npm config get cache` 获取 npm 缓存目录。
- 使用 `pip cache dir` 获取 Python pip 缓存目录。
- 使用 `go tool wails3-wake-cli cache` 获取 Wake 缓存目录，优先 `go tool`，不可用时回退 PATH 中的 `wails3-wake-cli`；两条路都不可用或获取失败时跳过 Wake 缓存，不报错。
- 使用 `hashFiles()` 生成依赖文件指纹。
- 使用 `runner.os` + `runner.arch` 区分操作系统与架构缓存。
- 使用 `restore-keys` 实现依赖变更后的部分缓存恢复。

## 4. 输入参数

| 参数          | 类型    | 默认值 | 说明                               |
|---------------|---------|--------|------------------------------------|
| go            | boolean | true   | 是否启用 Go 缓存（module + build） |
| golangci-lint | boolean | true   | 是否启用 golangci-lint 缓存        |
| pnpm          | boolean | true   | 是否启用 pnpm 缓存                 |
| npm           | boolean | true   | 是否启用 npm 缓存                  |
| pip           | boolean | true   | 是否启用 Python pip 缓存           |
| wails3-wake   | boolean | true   | 是否启用 Wails3 Wake 缓存          |

所有缓存默认启用，可以根据项目需求单独关闭。pnpm 与 npm 对应互斥的包管理器，按项目实际使用的那个启用即可。

## 5. 缓存 Key 设计

所有 Key 统一使用 `${{ runner.os }}-${{ runner.arch }}` 前缀。`runner.arch` 是 runner 内置上下文（X64 / ARM64），单 Job 没有 matrix 也能获取；架构前缀避免不同架构复用不合适的构建产物与分析缓存（覆盖 Wake Artifacts 的架构隔离要求，并统一应用到全部缓存）。

每个缓存段除了输入开关，还要求仓库里存在对应生态的依赖清单文件，缺失时该段自动跳过（不视为错误）：Go / golangci-lint 看 `go.mod` / `go.sum`，pnpm 看 `**/pnpm-lock.yaml`，npm 看 `**/package-lock.json`，pip 看 `**/requirements*.txt`，Wails3 看 `**/wails.yaml`。锁文件路径一律用 `**/` 通配，不写死子目录。

### Go Modules

```
key: ${{ runner.os }}-${{ runner.arch }}-go-mod-${{ hashFiles('**/go.sum') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-go-mod-
```

### Go Build

```
key: ${{ runner.os }}-${{ runner.arch }}-go-build-${{ hashFiles('**/go.sum') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-go-build-
```

### golangci-lint

```
key: ${{ runner.os }}-${{ runner.arch }}-golangci-lint-${{ hashFiles('**/go.sum') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-golangci-lint-
```

### pnpm

```
key: ${{ runner.os }}-${{ runner.arch }}-pnpm-${{ hashFiles('**/pnpm-lock.yaml') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-pnpm-
```

### npm

```
key: ${{ runner.os }}-${{ runner.arch }}-npm-${{ hashFiles('**/package-lock.json') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-npm-
```

### Python pip

```
key: ${{ runner.os }}-${{ runner.arch }}-pip-${{ hashFiles('**/requirements*.txt') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-pip-
```

### Wails3 Wake Project

```
key: ${{ runner.os }}-${{ runner.arch }}-wails3-wake-project-${{ hashFiles('**/wails.yaml', '**/go.sum', '**/pnpm-lock.yaml') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-wails3-wake-project-
```

### Wails3 Wake Artifacts

```
key: ${{ runner.os }}-${{ runner.arch }}-wails3-wake-artifacts-${{ hashFiles('**/wails.yaml', '**/go.sum', '**/pnpm-lock.yaml') }}
restore-keys: |
  ${{ runner.os }}-${{ runner.arch }}-wails3-wake-artifacts-
```

## 6. 使用方式

### 默认使用

```yaml
- name: Cache dependencies
  uses: dtapps/ci-templates/actions/cache@main
```

### Go 项目

```yaml
- name: Cache dependencies
  uses: dtapps/ci-templates/actions/cache@main
  with:
    pnpm: 'false'
    npm: 'false'
    wails3-wake: 'false'
```

### Wails3 项目

```yaml
- name: Cache dependencies
  uses: dtapps/ci-templates/actions/cache@main
```

### 根据条件启用缓存

```yaml
- name: Cache dependencies
  uses: dtapps/ci-templates/actions/cache@main
  with:
    golangci-lint: ${{ steps.dedup.outputs.skip != 'true' }}
```

## 7. 执行顺序与依赖

缓存 Action 应当在依赖安装、代码检查和构建之前执行。

执行前需要确保：

- Go 已经安装并完成环境配置（启用 Go 缓存时）。
- pnpm 已经安装（启用 pnpm 缓存时）。
- Node.js 和 npm 已经安装（启用 npm 缓存时）。
- Python 和 pip 已经安装（启用 pip 缓存时）。
- golangci-lint 已经安装（启用其缓存时）。
- Wails3 Wake CLI 已经安装，并且项目支持 `go tool wails3-wake-cli`（启用 Wake 缓存时）。Wake 缓存依赖 Go（CLI 判定与 `go.sum` 指纹都用到 Go），需同时启用 `go` 输入。Action 优先使用 `go tool wails3-wake-cli`，失败时回退 PATH 中的 `wails3-wake-cli`；两者都不可用或获取失败时跳过整个 Wails3 Wake 缓存（工作区 + 产物两条缓存步骤都不执行），并输出 `::warning::` 注解提示跳过原因，其它缓存段（Go / golangci-lint / pnpm / npm / pip）不受影响。`wails.yaml` 需位于工作区根（`cache project` 从执行目录向上查找）。

缓存目录获取失败时应让 Action 失败，避免静默跳过配置错误：取目录步骤声明 `shell: bash`（GitHub 以 `bash --noprofile --norc -eo pipefail` 执行，`-e` 与 `pipefail` 自带，无需显式指定），且取目录用赋值形式 `dir="$(cmd)"` 让命令退出码传递到步骤——`go env`、`pnpm config`、`npm config`、`pip cache` 任一命令出错即中断 Action。唯一例外是 Wails3 Wake：`go tool wails3-wake-cli` 与 PATH 中的 `wails3-wake-cli` 都不可用或获取失败时，跳过整个 Wails3 Wake 缓存（工作区 + 产物）而不中断，并通过 `::warning::` 注解打印跳过原因，其它缓存段不受影响。

## 8. 缓存管理原则

1. 每种缓存使用独立的缓存 Key。
2. 不同操作系统与架构之间默认隔离。
3. 依赖文件发生变化时生成新的缓存 Key。
4. 优先恢复完全匹配的缓存。
5. 完全匹配失败时使用 `restore-keys` 恢复旧缓存。
6. 不缓存密钥、Token、账号凭据等敏感信息。
7. 不重复缓存同一个目录。
8. 保留官方缓存自动保存机制，不额外实现上传和下载逻辑；`actions/cache` 在 Job 成功结束时自动保存新缓存，不需要额外的保存步骤。

## 9. 后续扩展

根据实际项目需求，可以逐步增加：

- Rust / Cargo 缓存
- Docker Buildx 缓存
- Bun 缓存
- Yarn 缓存
- 其他 Go 工具缓存

新增缓存时遵循统一的输入参数、目录获取、Key 命名和开关设计。

## 10. 版本管理

Action 统一由 `dtapps/ci-templates` 仓库维护。

调用方式：

```yaml
uses: dtapps/ci-templates/actions/cache@main
```

所有子目录 Action 共用仓库 Git Tag，不单独发布版本。

---

**设计目标：** 将缓存配置从各项目工作流中抽离，统一维护缓存策略，让项目工作流只需要负责安装环境、代码检查、构建和发布。
