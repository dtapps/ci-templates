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
- 在首个步骤「计算缓存指纹」中用 `hashFiles()` 一次性生成各段指纹并写入 `GITHUB_ENV`，后续步骤（含 post 阶段）只读环境变量。
- 默认使用 `runner.os` + `runner.arch` 作为 Key 前缀区分操作系统与架构缓存，可通过 `key-prefix` 输入整体覆盖。
- 平台无关缓存（Go Modules / pnpm / npm / pip）可通过 `shared` 输入跨系统共享：开启后这四类改用 `SHARED_KEY_PREFIX` 前缀（自定义 `key-prefix` 或固定 `shared`），Go Build / golangci-lint / Wails3 Wake 始终按系统与架构隔离。
- 使用 `restore-keys` 实现依赖变更后的部分缓存恢复。

## 4. 输入参数

| 参数          | 类型    | 默认值 | 说明                                                        |
|---------------|---------|--------|-------------------------------------------------------------|
| go            | boolean | true   | 是否启用 Go 缓存（module + build）                          |
| golangci-lint | boolean | true   | 是否启用 golangci-lint 缓存                                 |
| pnpm          | boolean | true   | 是否启用 pnpm 缓存                                          |
| npm           | boolean | true   | 是否启用 npm 缓存                                           |
| pip           | boolean | true   | 是否启用 Python pip 缓存                                    |
| wails3-wake   | boolean | true   | 是否启用 Wails3 Wake 缓存                                   |
| shared        | boolean | false  | 是否跨系统共享平台无关缓存（Go Modules / pnpm / npm / pip） |

所有缓存默认启用，可以根据项目需求单独关闭。pnpm 与 npm 对应互斥的包管理器，按项目实际使用的那个启用即可。

### 自定义 Key 前缀与指纹文件

以下输入全部可选，留空即保持默认行为，不需要写。

| 参数            | 默认值（留空时）                      | 说明                                      |
|-----------------|---------------------------------------|-------------------------------------------|
| key-prefix      | `${{ runner.os }}-${{ runner.arch }}` | 缓存 Key 前缀，首尾多余的 `-` 会被去掉    |
| go-mod-files    | `**/go.mod`                           | Go 缓存判定文件                           |
| go-sum-files    | `**/go.sum`                           | Go / golangci-lint / Wails3 Wake 指纹文件 |
| pnpm-lock-files | `**/pnpm-lock.yaml`                   | pnpm 指纹文件                             |
| npm-lock-files  | `**/package-lock.json`                | npm 指纹文件                              |
| pip-files       | `**/requirements*.txt`                | pip 指纹文件                              |
| wails-files     | `**/wails.yaml`                       | Wails3 Wake 指纹文件                      |

单个输入可写多个模式（用逗号分隔），例如 `go-sum-files: '**/go.sum, **/tools/go.sum'`。

## 5. 缓存 Key 设计

Key 前缀默认为 `${{ runner.os }}-${{ runner.arch }}`。`runner.arch` 是 runner 内置上下文（X64 / ARM64），单 Job 没有 matrix 也能获取；架构前缀避免不同架构复用不合适的构建产物与分析缓存。前缀可用 `key-prefix` 输入整体覆盖，首尾多余的 `-` 会被去掉后统一拼接。

前缀与指纹都在首个步骤「计算缓存指纹」中求值一次，结果分别写入 `GITHUB_ENV` 的 `KEY_PREFIX` 与 `*_HASH`，后续步骤（含 post 阶段）只读环境变量。原因：post 阶段 workspace 已被清理，此时再求值 `hashFiles()` 会直接报 `Fail to hash files under directory`。

每个缓存段除了输入开关，还要求对应指纹文件命中，未命中时该段指纹为空，缓存步骤自动跳过（不视为错误）。指纹文件默认值与可覆盖输入见第 4 章。

| 缓存                  | Key 模板                                                           | restore-keys                                   |
|-----------------------|--------------------------------------------------------------------|------------------------------------------------|
| Go Modules            | `${{ env.SHARED_KEY_PREFIX }}-go-mod-${{ env.GO_SUM_HASH }}`       | `${{ env.SHARED_KEY_PREFIX }}-go-mod-`         |
| Go Build              | `${{ env.KEY_PREFIX }}-go-build-${{ env.GO_SUM_HASH }}`            | `${{ env.KEY_PREFIX }}-go-build-`              |
| golangci-lint         | `${{ env.KEY_PREFIX }}-golangci-lint-${{ env.GO_SUM_HASH }}`       | `${{ env.KEY_PREFIX }}-golangci-lint-`         |
| pnpm                  | `${{ env.SHARED_KEY_PREFIX }}-pnpm-${{ env.PNPM_LOCK_HASH }}`      | `${{ env.SHARED_KEY_PREFIX }}-pnpm-`           |
| npm                   | `${{ env.SHARED_KEY_PREFIX }}-npm-${{ env.NPM_LOCK_HASH }}`        | `${{ env.SHARED_KEY_PREFIX }}-npm-`            |
| Python pip            | `${{ env.SHARED_KEY_PREFIX }}-pip-${{ env.PIP_LOCK_HASH }}`        | `${{ env.SHARED_KEY_PREFIX }}-pip-`            |
| Wails3 Wake Project   | `${{ env.KEY_PREFIX }}-wails3-wake-project-${{ env.WAKE_HASH }}`   | `${{ env.KEY_PREFIX }}-wails3-wake-project-`   |
| Wails3 Wake Artifacts | `${{ env.KEY_PREFIX }}-wails3-wake-artifacts-${{ env.WAKE_HASH }}` | `${{ env.KEY_PREFIX }}-wails3-wake-artifacts-` |

`shared` 输入开启时，Go Modules / pnpm / npm / pip 四类平台无关缓存改用 `SHARED_KEY_PREFIX` 作为前缀：未自定义 `key-prefix` 时为固定值 `shared`，三个系统写入与读取同一批缓存条目；已自定义 `key-prefix` 时沿用自定义值。关闭（默认）时 `SHARED_KEY_PREFIX` 与 `KEY_PREFIX` 相同，行为不变。Go Build / golangci-lint / Wails3 Wake 的内容与平台绑定，始终使用 `KEY_PREFIX` 隔离。

四类共享的跨系统安全性：Go Modules 存纯源码，pnpm store 与 npm cache 为内容寻址的 tarball 存储（不含 symlink），pip 缓存恢复后由 pip 按平台 wheel 标签自行选择，均与操作系统无关；缓存条目以 zip 归档跨系统传输由 `actions/cache` 处理，无需额外配置。

Wails3 Wake 的启用前提是 `wails.yaml` 与 `go.sum` 同时存在，指纹由两者组合而成（复用 `wails-files` / `go-sum-files` 的自定义值），不包含前端 lockfile，前端依赖变化不会使 Wake 缓存失效。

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

### 自定义 Key 前缀与指纹文件

```yaml
- name: Cache dependencies
  uses: dtapps/ci-templates/actions/cache@main
  with:
    key-prefix: app-linux-x64
    go-sum-files: '**/go.sum, **/tools/go.sum'
    npm-lock-files: '**/package-lock.json'
```

不写的输入全部按默认值处理，不需要显式声明。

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
2. 不同操作系统与架构之间默认隔离；平台无关的 Go Modules / pnpm / npm / pip 四类可通过 `shared` 输入开启跨系统共享。
3. 依赖文件发生变化时生成新的缓存 Key。
4. 优先恢复完全匹配的缓存。
5. 完全匹配失败时使用 `restore-keys` 恢复旧缓存。
6. 不缓存密钥、Token、账号凭据等敏感信息。
7. 不重复缓存同一个目录。
8. 保留官方缓存自动保存机制，不额外实现上传和下载逻辑；`actions/cache` 在 Job 成功结束时自动保存新缓存，不需要额外的保存步骤。
9. 指纹与 Key 前缀统一在主阶段计算一次，`key` / `restore-keys` 只引用环境变量，不在 post 阶段重新求值 `hashFiles()`。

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

## 11. 交给 AI 落地（可直接复制）

本文件：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/cache/README.md

Action 定义：https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/cache/action.yml

```text
在当前仓库的 GitHub Actions 工作流中接入 ci-templates 的缓存 Action。

必读文件：
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/cache/README.md（输入参数、缓存 Key 设计、前置条件）
- https://raw.githubusercontent.com/dtapps/ci-templates/main/actions/cache/action.yml（Action 定义，含默认值）

执行要求：
1. 缓存步骤放在安装依赖、代码检查、构建之前。
2. uses 固定为 dtapps/ci-templates/actions/cache@<ref>，ref 写当前仓库实际锁定的 ci-templates 版本 Tag，禁止写 @main。
3. 只开启项目真实用到的缓存类型，其余显式设为 'false'：go / golangci-lint / pnpm / npm / pip / wails3-wake。
4. 需要自定义 Key 前缀或指纹文件时使用 key-prefix / go-mod-files / go-sum-files / pnpm-lock-files / npm-lock-files / pip-files / wails-files；不写则保持默认。多系统矩阵构建且想共用平台无关缓存时，追加 shared: 'true'。
5. 不要额外添加 checkout、setup-go、安装依赖等本 Action 不负责的步骤。
6. 落地后说明：仓库实际存在哪些依赖清单文件，哪些缓存类型会被自动跳过。
```

---

**设计目标：** 将缓存配置从各项目工作流中抽离，统一维护缓存策略，让项目工作流只需要负责安装环境、代码检查、构建和发布。
