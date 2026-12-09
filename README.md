# ci-templates

CNB（云原生构建）流水线模板与配套脚本仓库。业务仓库通过 `.cnb.yml` 的 `include` 引用本仓库的 YAML，即可复用代码评审、安全扫描、SCA、Code Wiki、知识库构建与 Release / 公告清理，并把结果统一推送到企业微信 / 飞书 / 钉钉。

[![CNB 访问](https://commit.cool/badge/visit/dtapp/ci-templates)](https://cnb.cool/dtapp/ci-templates) [![CNB 仓库年龄](https://commit.cool/badge/age/dtapp/ci-templates)](https://cnb.cool/dtapp/ci-templates) [![CNB 主要语言](https://commit.cool/badge/language/dtapp/ci-templates)](https://cnb.cool/dtapp/ci-templates) [![CNB 许可证](https://commit.cool/badge/license/dtapp/ci-templates)](https://cnb.cool/dtapp/ci-templates)

[![npm 版本](https://img.shields.io/npm/v/@dtapp/ci-templates?label=npm)](https://www.npmjs.com/package/@dtapp/ci-templates) [![npm 月下载](https://img.shields.io/npm/dm/@dtapp/ci-templates?label=%E6%9C%88%E4%B8%8B%E8%BD%BD)](https://www.npmjs.com/package/@dtapp/ci-templates) [![npm 近18月下载](https://img.shields.io/npm/d18m/@dtapp/ci-templates?label=%E8%BF%9118%E6%9C%88%E4%B8%8B%E8%BD%BD)](https://www.npmjs.com/package/@dtapp/ci-templates) [![许可证](https://img.shields.io/npm/l/@dtapp/ci-templates?label=%E8%AE%B8%E5%8F%AF%E8%AF%81)](https://github.com/dtapps/ci-templates/blob/main/LICENSE) [![安装体积](https://img.shields.io/npm/unpacked-size/@dtapp/ci-templates?label=%E5%AE%89%E8%A3%85%E4%BD%93%E7%A7%AF)](https://www.npmjs.com/package/@dtapp/ci-templates) [![jsDelivr 月下载](https://data.jsdelivr.com/v1/package/npm/@dtapp/ci-templates/badge)](https://www.jsdelivr.com/package/npm/@dtapp/ci-templates) [![Socket 安全评分](https://socket.dev/api/badge/npm/package/@dtapp/ci-templates)](https://socket.dev/npm/package/@dtapp/ci-templates)

## 模板一览

| 文件                                | 触发事件                                             | 作用                                                                                               |
|-------------------------------------|------------------------------------------------------|----------------------------------------------------------------------------------------------------|
| `code-review.yml`                   | `pull_request`                                       | 调用 `cnbcool/code-review` 做 AI 代码评审，输出 `code_review.json`，渲染后通知三个 IM 平台         |
| `cnb-sechook.yml`                   | `pull_request`                                       | 读取 `cnbcool/cnb-sechook` 生成的 `sec_overview.md`，汇总敏感信息与漏洞统计并通知                  |
| `sca.yml`                           | `push`、`pull_request.target`                        | 开源组件漏洞 / License 全量与增量扫描、SBOM 生成；PR 侧开启 `high` 门禁，结果通过 `endStages` 通知 |
| `code-security-config.yml`          | `pull_request`                                       | 调用 `cnbcool/code-security-config validate` 自检代码安全扫描配置                                  |
| `codewiki.yml`                      | `web_trigger_codewiki`                               | 生成 Code Wiki，文档写入 `/${CNB_BUILD_WORKSPACE}/${CNB_REPO_SLUG}/codewiki`                       |
| `codewiki-tag-push.yml`             | `tag_push`、`web_trigger_codewiki`                   | 同 `codewiki.yml`，额外在 Tag push 时生成                                                          |
| `knowledge-base.yml`                | `push`                                               | 仅分支推送时构建知识库                                                                             |
| `knowledge-base-tag-push-issue.yml` | `push`、`tag_push`、`issue.*`                        | 同 `knowledge-base.yml`，额外在 Tag push 与 Issue 创建 / 关闭 / 重开 / 更新 / 评论时同步           |
| `release-cleanup.yml`               | `crontab`、`web_trigger_release_cleanup`             | `by_count` 保留最近 3 个，同时清理 Git Tag                                                         |
| `release-cleanup-by-count-5.yml`    | `crontab`、`web_trigger_release_cleanup_by_count_5`  | `by_count` 保留最近 5 个，同时清理 Git Tag                                                         |
| `release-cleanup-by-count-10.yml`   | `crontab`、`web_trigger_release_cleanup_by_count_10` | `by_count` 保留最近 10 个，同时清理 Git Tag                                                        |
| `release-cleanup-by-count-20.yml`   | `crontab`、`web_trigger_release_cleanup_by_count_20` | `by_count` 保留最近 20 个，同时清理 Git Tag                                                        |
| `release-cleanup-by-count-30.yml`   | `crontab`、`web_trigger_release_cleanup_by_count_30` | `by_count` 保留最近 30 个，同时清理 Git Tag                                                        |
| `release-cleanup-by-count-50.yml`   | `crontab`、`web_trigger_release_cleanup_by_count_50` | `by_count` 保留最近 50 个，同时清理 Git Tag                                                        |
| `release-cleanup-by-days-30.yml`    | `crontab`、`web_trigger_release_cleanup_by_days_30`  | `by_days` 保留最近 30 天，只删 Release 不动 Git Tag                                                |
| `release-cleanup-by-days.yml`       | `crontab`、`web_trigger_release_cleanup_by_days`     | `by_days` 保留最近 90 天，只删 Release 不动 Git Tag                                                |
| `release-cleanup-by-days-180.yml`   | `crontab`、`web_trigger_release_cleanup_by_days_180` | `by_days` 保留最近 180 天，只删 Release 不动 Git Tag                                               |
| `release-cleanup-regex.yml`         | `crontab`、`web_trigger_release_cleanup_regex`       | `regex` 清理 `test-` / `tmp-` / `ci-` / `dev-` 开头的版本，正式版不受影响                          |
| `release-cleanup-dry-run.yml`       | `crontab`、`web_trigger_release_cleanup_dry_run`     | 预演模板：`dry_run: true`，只列出待删除清单，不执行删除                                            |
| `announcement-cleanup.yml`          | `crontab`、`web_trigger_announcement_cleanup`        | 关闭超过 7 天未更新、带「发版公告」标签的 Issue                                                    |
| `announcement-cleanup-15.yml`       | `crontab`、`web_trigger_announcement_cleanup_15`     | 同 `announcement-cleanup.yml`，过期阈值改为 15 天                                                  |
| `announcement-cleanup-30.yml`       | `crontab`、`web_trigger_announcement_cleanup_30`     | 同 `announcement-cleanup.yml`，过期阈值改为 30 天                                                  |
| `announcement-cleanup-180.yml`      | `crontab`、`web_trigger_announcement_cleanup_180`    | 同 `announcement-cleanup.yml`，过期阈值改为 180 天                                                 |

> 除表中事件外，每个模板还注册了 `api_trigger*` 事件，可通过 OPENAPI 或 `cnb:trigger` 手动执行，见 [API 触发](#api-触发)。
>
> `codewiki.yml` 与 `codewiki-tag-push.yml`、`knowledge-base.yml` 与 `knowledge-base-tag-push-issue.yml` 分别是二选一；同时 include 会让同一事件被重复定义，行为不可预期。
>
> 四个 `announcement-cleanup*.yml` 也按仓库需要只 `include` 一个：事件名互不冲突，但多个一起跑会用不同阈值重复关闭同一批公告。定时任务以 `announcement-cleanup.yml` 的 `01:00` 为基准按 5 分钟错峰：`-15` 为 `01:05`、`-30` 为 `01:10`、`-180` 为 `01:15`。

### Release 清理模板怎么选

这些 Release 清理模板互斥，**按仓库节奏只 `include` 一个**；同时引入多个会在不同时间反复清理同一批版本，规则还会互相覆盖。

| 模板                              | 清理规则                                           | 删除范围      | 推荐场景                                        |
|-----------------------------------|----------------------------------------------------|---------------|-------------------------------------------------|
| `release-cleanup.yml`             | `by_count`，`keep: 3`                              | Release + Tag | 每天多次构建，只保留最近几个用于回滚            |
| `release-cleanup-by-count-5.yml`  | `by_count`，`keep: 5`                              | Release + Tag | 每天 1 次构建，保留约一周                       |
| `release-cleanup-by-count-10.yml` | `by_count`，`keep: 10`                             | Release + Tag | 每天 1 次构建，保留约两周                       |
| `release-cleanup-by-count-20.yml` | `by_count`，`keep: 20`                             | Release + Tag | 每天多次构建，保留约三周                        |
| `release-cleanup-by-count-30.yml` | `by_count`，`keep: 30`                             | Release + Tag | 每天多次构建，保留约一个月                      |
| `release-cleanup-by-count-50.yml` | `by_count`，`keep: 50`                             | Release + Tag | 需要长期回溯旧构建，又不想无限堆积              |
| `release-cleanup-by-days-30.yml`  | `by_days`，`days: 30`                              | 仅 Release    | 只关心最近一个月的构建                          |
| `release-cleanup-by-days.yml`     | `by_days`，`days: 90`                              | 仅 Release    | 发版节奏不固定，按数量不好估算保留窗口          |
| `release-cleanup-by-days-180.yml` | `by_days`，`days: 180`                             | 仅 Release    | 低频发版，需要保留半年                          |
| `release-cleanup-regex.yml`       | `regex`，按 `test` / `tmp` / `ci` / `dev` 前缀匹配 | Release + Tag | 手工测试版本堆积，想按名字清掉而不碰正式版      |
| `release-cleanup-dry-run.yml`     | `by_count`，`keep: 5`，`dry_run`                   | 只列不删      | 首次接入或修改 `keep` / `days` / `regex` 后预演 |

选择建议：

- 不知道选哪个就先 `include` `release-cleanup-dry-run.yml`，跑一次看日志里的「计划删除」清单，再换成真实模板。
- 数量档之间只有 `keep` 不同，天数档之间只有 `days` 不同；没有想要的数字时，复制最接近的模板改一个数字即可。
- 所有模板的 `protect` 都会保住正式版、`latest` / `stable` 与 `rc` / `beta` / `alpha`，`by_count` 下受保护版本不占保留名额。
- `delete_git_tag: true` 删除 Tag 不可恢复；`by_days` 模板默认只删 Release，需要连 Tag 一起清时再改。
- 所有模板的定时任务以 `release-cleanup.yml` 的 `02:00`（`crontab: 0 2 * * *`）为基准，其余模板按 5 分钟依次错峰：`release-cleanup-by-count-5` 为 `02:05`、`by-count-10` 为 `02:10`、`by-count-20` 为 `02:15`、`by-count-30` 为 `02:20`、`by-count-50` 为 `02:25`、`by-days-30` 为 `02:30`、`by-days-180` 为 `02:35`、`by-days` 为 `02:40`、`dry-run` 为 `02:45`、`regex` 为 `02:50`。

```yaml
include:
  - https://cnb.cool/dtapp/ci-templates/-/blob/main/release-cleanup-by-count-10.yml
```

## 在业务仓库中接入

在目标仓库根目录的 `.cnb.yml` 中按需 `include`：

```yaml
include:
  - https://cnb.cool/dtapp/ci-templates/-/blob/main/code-review.yml
  - https://cnb.cool/dtapp/ci-templates/-/blob/main/cnb-sechook.yml
  - https://cnb.cool/dtapp/ci-templates/-/blob/main/sca.yml
```

说明：

- URL 格式为 `https://cnb.cool/<repo-slug>/-/blob/<ref>/<file>`；生产环境建议把 `main` 换成固定的分支或 tag，避免模板变更影响构建。
- 合并规则：本地 `.cnb.yml` 覆盖 `include` 的内容，`include` 数组中后引入的文件覆盖先引入的文件。
- 通知类模板通过 `imports` 从私有仓库 `https://cnb.cool/dtapp/envs/-/blob/main/webhook.yml` 注入 webhook 密钥；跨仓库引用时需要在该配置文件中配置 `allow_slugs` / `allow_events` 等访问权限。
- 需要的环境变量：`WECOM_BOT_WEBHOOK`、`FEISHU_BOT_WEBHOOK`、`DINGTALK_BOT_WEBHOOK`、`DINGTALK_BOT_SECRET`。模板中的通知 stage 均设置了 `allowFailure: true`，通知失败不会阻塞主流程。
- 渲染脚本默认不在业务仓库中；stage 会在 `scripts/ci/render-ci-notice.sh` 不存在时从 `https://cnb.cool/dtapp/ci-templates/-/git/raw/main/scripts/ci/render-ci-notice.sh` 下载，因此构建环境需要能访问 `cnb.cool`。也可以提前把脚本复制到目标仓库的同名路径，跳过下载。

更多背景见 CNB 文档：[文件引用](https://docs.cnb.cool/zh/build/file-reference.html)、[语法手册 · include](https://docs.cnb.cool/zh/build/grammar.html#include)、[触发规则](https://docs.cnb.cool/zh/build/trigger-rule.html)。

## API 触发

每个模板都在 `'**'` 下额外注册了一个 `api_trigger*` 事件（CNB 要求事件名以 `api_trigger` 或 `api_trigger_` 开头），因此除了原有的 `push` / `pull_request` / `crontab` / `web_trigger`，还可以通过 API 手动执行：

| 模板                              | API 事件名                                |
|-----------------------------------|-------------------------------------------|
| `code-review.yml`                 | `api_trigger_code_review`                 |
| `cnb-sechook.yml`                 | `api_trigger_cnb_sechook`                 |
| `sca.yml`                         | `api_trigger_sca`                         |
| `code-security-config.yml`        | `api_trigger_code_security_config`        |
| `codewiki.yml`                    | `api_trigger_codewiki`                    |
| `knowledge-base.yml`              | `api_trigger_knowledge_base`              |
| `announcement-cleanup.yml`        | `api_trigger_announcement_cleanup`        |
| `announcement-cleanup-15.yml`     | `api_trigger_announcement_cleanup_15`     |
| `announcement-cleanup-30.yml`     | `api_trigger_announcement_cleanup_30`     |
| `announcement-cleanup-180.yml`    | `api_trigger_announcement_cleanup_180`    |
| `release-cleanup.yml`             | `api_trigger_release_cleanup`             |
| `release-cleanup-by-count-5.yml`  | `api_trigger_release_cleanup_by_count_5`  |
| `release-cleanup-by-count-10.yml` | `api_trigger_release_cleanup_by_count_10` |
| `release-cleanup-by-count-20.yml` | `api_trigger_release_cleanup_by_count_20` |
| `release-cleanup-by-count-30.yml` | `api_trigger_release_cleanup_by_count_30` |
| `release-cleanup-by-count-50.yml` | `api_trigger_release_cleanup_by_count_50` |
| `release-cleanup-by-days-30.yml`  | `api_trigger_release_cleanup_by_days_30`  |
| `release-cleanup-by-days.yml`     | `api_trigger_release_cleanup_by_days`     |
| `release-cleanup-by-days-180.yml` | `api_trigger_release_cleanup_by_days_180` |
| `release-cleanup-regex.yml`       | `api_trigger_release_cleanup_regex`       |
| `release-cleanup-dry-run.yml`     | `api_trigger_release_cleanup_dry_run`     |

调用方式一：OPENAPI / curl（令牌需要 `repo-cnb-trigger:rw` 权限）：

```sh
curl -sS -X POST "https://api.cnb.cool/<repo-slug>/-/build/start" \
  -H "Authorization: Bearer $CNB_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"branch":"main","event":"api_trigger_release_cleanup_by_count_10","title":"手动清理 Release"}'
```

调用方式二：流水线内使用内置步骤 `cnb:trigger` 跨仓库触发：

```yaml
main:
  push:
    - stages:
        - name: 触发清理
          type: cnb:trigger
          options:
            slug: dtapp/your-repo
            branch: main
            event: api_trigger_release_cleanup_by_count_10
```

注意：

- `api_trigger` 可以指定 `branch` / `sha`，实际执行的是该版本上的模板配置。
- API 触发没有 PR 上下文（`CNB_PULL_REQUEST_*` 为空），依赖 PR 的功能（PR 评论、增量扫描基线）可能不可用；`sca` 的 API 事件固定走全量扫描。
- `codewiki-tag-push.yml` 复用 `api_trigger_codewiki`，`knowledge-base-tag-push-issue.yml` 复用 `api_trigger_knowledge_base`，替换原模板后调用方无需改动。
- 清理类模板的 API 事件与定时任务复用同一份配置，`dry_run` / `keep` / `days` 不因触发方式改变。

## 通知正文渲染脚本

`scripts/ci/render-ci-notice.sh` 是三个通知模板共用的 POSIX sh 脚本，把插件输出统一渲染成三种平台的正文：

```sh
sh scripts/ci/render-ci-notice.sh sechook [输出.md]
sh scripts/ci/render-ci-notice.sh review  [输出.md]
sh scripts/ci/render-ci-notice.sh sca full|diff [输出.md]
sh scripts/ci/render-ci-notice.sh --self-test
```

每次渲染会生成：

- `<name>_notice.md`：Markdown 版，链接为 `[查看详情](URL)`，供企业微信 `fromFile` 和钉钉 `content` 使用；
- `<name>_notice.txt`：纯文本版，URL 裸写，供脚本内部继续转换；
- `<name>_notice_feishu.json`：飞书 `post` 富文本，链接是可点击的 `a` 标签。

正文通过 `##[set-output ...]` 以 base64 导出，对应 key 分别为 `scan` / `scan_text`、`review` / `review_text`、`sca` / `sca_text`。脚本依赖 `jq`、`curl`、`base64`、`date`，流水线中使用镜像 `docker.cnb.cool/dtapp/alpine:latest`；本地自检需先安装 `jq`。

## 脚本同步（`scripts/ci/fetch-scripts.sh`）

`scripts/ci/fetch-scripts.sh` 是给业务仓库用的自举脚本：文件顶部固定各源地址和一份脚本清单，运行时按清单把脚本下载到**与模板仓库完全一致的相对路径**。业务仓库只要保留这一个文件，就不必手工复制或逐个跟版本。

首次接入时在业务仓库根目录执行（落盘路径与模板仓库一致，仍是 `scripts/ci/fetch-scripts.sh`；推荐走 CNB）：

```sh
mkdir -p scripts/ci
curl -fsSL https://cnb.cool/dtapp/ci-templates/-/git/raw/main/scripts/ci/fetch-scripts.sh -o scripts/ci/fetch-scripts.sh
chmod +x scripts/ci/fetch-scripts.sh
sh scripts/ci/fetch-scripts.sh            # 再按清单拉齐其余脚本
```

也可以把下面三个目标加进业务仓库的 `Makefile`，之后用 `make` 完成同样的操作。它们只服务于业务仓库（模板仓库自身已有 `scripts/ci/fetch-scripts.sh`，没有这几个目标）；`install-fetch-scripts` 是首次自举，按 CI 平台自动选 GitHub / CNB 源，下载脚本本身、赋可执行位并立即按清单拉齐：

```make
#####################
## 同步 相关
#####################

# 首次自举：下载 fetch-scripts.sh 自身，再按清单拉齐其余脚本（按 CI 平台自动选源）
.PHONY: install-fetch-scripts
install-fetch-scripts:
	@platform=default; \
	if [ "$${GITHUB_ACTIONS:-}" = "true" ]; then \
		platform=github; \
	elif [ "$${CNB:-}" = "true" ]; then \
		platform=cnb; \
	fi; \
	case "$$platform" in \
		github) url='https://raw.githubusercontent.com/dtapps/ci-templates/main/scripts/ci/fetch-scripts.sh' ;; \
		*) url='https://cnb.cool/dtapp/ci-templates/-/git/raw/main/scripts/ci/fetch-scripts.sh' ;; \
	esac; \
	mkdir -p scripts/ci; \
	echo "[Scripts] 安装 fetch-scripts.sh (platform=$$platform, url=$$url)"; \
	curl -fsSL "$$url" -o scripts/ci/fetch-scripts.sh; \
	chmod +x scripts/ci/fetch-scripts.sh; \
	sh scripts/ci/fetch-scripts.sh

# 同步 CI 模板脚本（缺失下载，sha256 不同则更新）
.PHONY: fetch-scripts
fetch-scripts:
	@echo "[Scripts] 同步 CI 模板脚本..."
	sh scripts/ci/fetch-scripts.sh

# 只更新 fetch-scripts.sh 自身（按 CI 平台自动选源）
.PHONY: update-fetch-scripts
update-fetch-scripts:
	@platform=default; \
	if [ "$${GITHUB_ACTIONS:-}" = "true" ]; then \
		platform=github; \
	elif [ "$${CNB:-}" = "true" ]; then \
		platform=cnb; \
	fi; \
	case "$$platform" in \
		github) url='https://raw.githubusercontent.com/dtapps/ci-templates/main/scripts/ci/fetch-scripts.sh' ;; \
		*) url='https://cnb.cool/dtapp/ci-templates/-/git/raw/main/scripts/ci/fetch-scripts.sh' ;; \
	esac; \
	echo "[Scripts] 更新 fetch-scripts.sh 自身 (platform=$$platform, url=$$url)"; \
	curl -fsSL "$$url" -o scripts/ci/fetch-scripts.sh
```

三个目标的分工：`install-fetch-scripts` 用于新仓库或脚本被删后重建，会顺带执行一次同步；`fetch-scripts` 是日常同步（清单里的脚本缺失就下载，已存在的比 sha256，不同才覆盖）；`update-fetch-scripts` 只换自举脚本本身、不碰其它脚本，想换分支或 tag 时改里面的 URL 的 `main` 即可。

之后日常同步只需：

```sh
sh scripts/ci/fetch-scripts.sh            # 同步：缺失的下载，已存在的比 sha256，不同则更新
sh scripts/ci/fetch-scripts.sh --force    # 不做比对，已存在也直接覆盖
sh scripts/ci/fetch-scripts.sh --check    # 只查存在性（不下载、不比对），缺失时退出码 1
sh scripts/ci/fetch-scripts.sh --list     # 查看清单与候选源顺序
sh scripts/ci/fetch-scripts.sh --npm-version 0.0.1-nightly.20261126  # 指定 npm 包版本或 dist-tag
sh scripts/ci/fetch-scripts.sh --with release          # 额外拉 3 个 generate-*.sh（见下表）
sh scripts/ci/fetch-scripts.sh --with fpk              # 额外拉 fpk 打包脚本 → scripts/goreleaser/
sh scripts/ci/fetch-scripts.sh --with wails3           # 额外拉 3 个 wails3 脚本 → scripts/goreleaser/
sh scripts/ci/fetch-scripts.sh --with goreleaser       # 等价于 fpk + wails3
sh scripts/ci/fetch-scripts.sh --with release,goreleaser  # 逗号分隔组合，也可重复 --with
```

`--with` 只在基础清单上追加，不传时行为不变。可用分组：

| 分组         | 额外下载的脚本                                                               | 落盘位置              |
|--------------|------------------------------------------------------------------------------|-----------------------|
| `release`    | `generate-sha256sums.sh`、`generate-build-time.sh`、`generate-git-commit.sh` | `scripts/ci/`         |
| `fpk`        | `package-fpk.sh`                                                             | `scripts/goreleaser/` |
| `wails3`     | `merge-wails3-artifacts.sh`、`package-wails3.sh`、`wails3-config.sh`         | `scripts/goreleaser/` |
| `goreleaser` | `fpk` + `wails3`                                                             | 同上                  |

也可以用环境变量 `CI_TEMPLATES_WITH=release,fpk` 代替 `--with`，两者可叠加，重复分组自动去重。`--list` 会显示当前分组与「源路径 → 落盘路径」的对应关系，`--check` 同样会核对 with 分组里的脚本。

注意：

- 三个 `generate-*.sh` 原先在基础清单里，现在归到 `release` 分组；业务仓库若还在用，需要显式带上 `--with release`。
- fpk / wails3 脚本在模板仓库的 `skills/` 下，而 npm 包只发布 `scripts/` 与 `dist/`，所以这几项只能从 CNB / GitHub / Gitee / GitLab 四个仓库源拉取；四个源全不可达时只有 with 分组会失败，基础清单不受影响。
- 脚本落到 `scripts/goreleaser/` 后，业务仓库调用路径要按实际落点写（如 `sh scripts/goreleaser/package-fpk.sh`），skill 文档里的 `scripts/xxx.sh` 示例需相应调整。

源分三类：四个仓库源、npm CDN、npm registry 与镜像，固定顺序为 `CNB → GitHub → Gitee → GitLab → jsdelivr → unpkg → npm → npmmirror → tencent`（包已发布到 npm：`@dtapp/ci-templates`）。脚本探测当前 CI 平台并用同平台仓库作为起点源，起点源排第一；**其余源一律按上述固定顺序尝试**，所以四个仓库源始终在 npm 源之前（GitHub 环境下 `cnb / gitee / gitlab` 也会排在 `npmmirror` 前面，不会被挪到末尾）；一个都匹配不上（本地开发等）时默认 CNB。某个源取不到文件（超时、404）会自动换下一个源，回退是每个文件独立的，全部失败才报错；加 `--no-fallback` 可关掉回退。也可用 `--source` 指定起点源，`CI_TEMPLATES_REF` 固定仓库分支或 tag（默认 `main`），`CI_TEMPLATES_NPM_VERSION` 固定 npm 版本或 dist-tag（默认 `latest`）。

各平台下载地址格式不同：GitLab 是 `/-/raw/<ref>/<path>`，Gitee 是 `/raw/<ref>/<path>`（302 到内容域，靠 `curl -L` 跟随）。

npm 源分两种取法：jsDelivr（`cdn.jsdelivr.net/npm/<包>@<版本>/<path>`）和 unpkg（`unpkg.com/<包>@<版本>/<path>`，`app.unpkg.com` 只是文件浏览界面）能按路径直接取单文件；官方 registry 和镜像（`registry.npmjs.org` / `registry.npmmirror.com` / `mirrors.cloud.tencent.com/npm`）只有整包接口，脚本会先把 `<包>-<版本>.tgz` 下载到临时目录（每次运行每个镜像最多一次）再用 `tar -xzOf` 取单个文件，因此这类源额外依赖 `tar`。`latest` / dist-tag 会先向对应 registry 解析成具体版本号，整包路径里用具体版本。

本地已有同名文件时不会直接信任：先下载远端内容算 sha256，与本地一致就跳过、不一致就覆盖，所以仓库里不会停着旧版本脚本。下载先写临时文件、比对通过才 `mv`，失败不会破坏已有文件；`.sh` 必须以 `#!` 开头才落盘，避免把错误页面写成脚本。当前基础清单见 `fetch-scripts.sh` 的 `manifest_base()`：`scripts/format.sh`、`scripts/lib.sh`、`scripts/get-build-time.sh`，以及 `scripts/ci/` 下的 `delete-release.sh`、`describe-artifact.sh`、`render-ci-notice.sh`、`goreleaser-config.sh`；`generate-sha256sums.sh` / `generate-build-time.sh` / `generate-git-commit.sh` 已移入 `release` 分组，需要用 `--with release` 才会拉取。注意 `scripts/format.sh` 现在要求仓库根有 `.formatrc` 才能运行，而项目配置（目标、排除等）各仓库不同、不随脚本下发，需要在业务仓库里自己建一份，否则脚本会直接退出（退出码 2）。

时间 / 日期的取值与时区约定见 [`scripts/ci/time-and-date.md`](scripts/ci/time-and-date.md)（CNB 用北京时间，其余用 UTC）。

## 格式化

`Makefile` 提供配置 / 文档类文件的格式化入口，底层是 `scripts/format.sh`：

```sh
make format                 # YAML + JSON + SQL + Markdown + Dockerfile + Shell
make format-yaml            # 仅 YAML，其余同理：format-json / format-sql / format-markdown / format-docker / format-shell
scripts/format.sh yaml      # 直接调用脚本，支持 yaml|json|sql|shell|markdown|docker|all
FORMAT_STRICT=1 make format # 工具缺失时直接失败（默认只打印安装提示并跳过）
```

涉及工具：`yamlfmt`、`gojq`、`sql-formatter`、`markdownfmt`、`shfmt`、`dockerfmt`。脚本不会自动安装工具，缺失时会打印对应的 `go install` 命令。项目配置放在仓库根的 `.formatrc`（bash 赋值语法，脚本启动时 `source` 它）：参数、文件名匹配、目标、排除都在里面，与 `scripts/format.sh` 顶部的默认配置区一一对应，写了的项覆盖默认值，和默认值相同的项可以直接删掉、删掉即跟随脚本默认；工具命令与安装提示属于通用值，留在脚本里。**配置文件必需**，找不到就直接退出（退出码 2），不做任何格式化。移植到其他项目时，复制 `scripts/format.sh` 与 `scripts/lib.sh`，再照本仓库 `.formatrc` 的样子写一份即可，脚本本身不用动。需要另一份配置（比如多个项目共享）时用 `FORMAT_CONFIG=/path/to/rc` 指定。

7 个步骤都支持排除，配置项分别是 `YAML_EXCLUDES`、`JSON_EXCLUDES`、`JSON5_EXCLUDES`、`SQL_EXCLUDES`、`SHELL_EXCLUDES`、`MARKDOWN_EXCLUDES`、`DOCKER_EXCLUDES`，都写在 `.formatrc` 里。模式是 glob：写具体文件就排除那个文件（如 `"package.json"`），写 `"./vendor/*"` 就排除整个目录下的内容，对目录扫描结果和显式列出的目标同样生效，命中的会打印「跳过被排除的 X 目标」。

工具解析按三段式进行：仓库有 `go.mod` 且该工具已用 `tool` 指令声明时，优先用 `go tool <工具名>`（版本随 `go.mod` 锁定，不依赖 PATH）；否则回退到 PATH 里的同名命令；两者都不可用才跳过（`FORMAT_STRICT=1` 时改为失败）。用 `go get -tool github.com/google/yamlfmt/cmd/yamlfmt@latest` 这类命令即可把工具声明进 `go.mod`，之后无需再单独安装。

## 脚本压缩

`make minify-shell` 把 `scripts/` 下的 shell 脚本生成紧凑副本，产物在 `dist/minify/`（已加入 `.gitignore`），原文件不动：

```sh
make minify-shell                  # 压缩全部 .sh
make minify                        # 全部压缩产物（目前只有 Shell）
scripts/minify.sh shell a.sh b.sh  # 只压指定文件
MINIFY_OUT=build/min make minify   # 换产物目录
```

压缩会删掉整行注释和空行，但有三处必须原样保留，否则脚本会被改坏：shebang；第 2 行到第一个空行的头部注释块（`delete-release.sh` / `fetch-scripts.sh` 的 `usage()` 靠 `sed -n '2,/^$/p' "$0"` 从这里取正文，删了 `--help` 就废）；以及 heredoc 内部（脚本清单、自检用例都在里面）。行首缩进同样不动。

每个产物写入前都会过两道校验：按 shebang 选 `sh -n` / `bash -n` 做语法检查，并比对头部用法段与原文件一致；任一不通过就报错且不写盘。

## 仓库

| 平台    | 地址                                   |
|---------|----------------------------------------|
| CNB     | https://cnb.cool/dtapp/ci-templates    |
| GitHub  | https://github.com/dtapps/ci-templates |
| Gitea   | https://gitea.com/dtapps/ci-templates  |
| GitLab  | https://gitlab.com/dtapps/ci-templates |
| Gitee   | https://gitee.com/dtapps/ci-templates  |
| GitCode | https://gitcode.com/dtapp/ci-templates |

## 许可证

见 [LICENSE](LICENSE) 文件。

## Star 走势

<details>
<summary><b>点击展开查看图表</b></summary>

**CNB**

[![CNB Star 走势](https://commit.cool/stars/dtapp/ci-templates)](https://cnb.cool/dtapp/ci-templates)

**GitHub**

[![Star 走势](https://api.star-history.com/chart?repos=dtapps/ci-templates&type=date&legend=top-left)](https://www.star-history.com/?repos=dtapps%2Fci-templates&type=date&legend=top-left)

</details>

## 下载量统计图

<details>
<summary><b>点击展开查看图表</b></summary>

[![下载量统计图](https://release-monitor.com/chart/dtapps/ci-templates.svg?stable=5)](https://release-monitor.com/#/dtapps/ci-templates)

</details>
