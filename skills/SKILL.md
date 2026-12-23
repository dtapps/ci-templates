# Skills 索引

> GoReleaser 系列规范均**仅用于 Golang（Go）项目**的打包，非 Go 项目不适用。除 Wails3 规范外，所有变体都含默认关闭的 UPX 配置，开启方式见各 SKILL 的「UPX 压缩」章节。 Renovate 配置规范适用于任意语言仓库的 `.github/renovate.json5`，不限 Go。

| 技能                                                                                                            | 用途                                                                                                                                     |
|-----------------------------------------------------------------------------------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------|
| [GoReleaser 打包规范](goreleaser-packaging-spec/SKILL.md)                                                       | 定义 GoReleaser 打包产物的命名模板、版本写法、包内元数据与校验规则，覆盖归档、deb、rpm、apk 与 pkg.tar.zst。                             |
| [GoReleaser 打包规范（全部架构）](goreleaser-packaging-spec-all-arch/SKILL.md)                                  | 通用规范的全架构变体：linux 13 个、darwin 2 个、windows 3 个 `GOARCH`，按 OS 分条目构建，覆盖归档与 Linux 包格式契约。                   |
| [GoReleaser 打包规范（全部架构 CLI）](goreleaser-packaging-spec-all-arch-cli/SKILL.md)                          | 全架构变体的 CLI 子集：linux 13 个、darwin 2 个、windows 3 个 `GOARCH`，按 OS 分条目构建；只出归档与 `SHA256SUMS`。                      |
| [GoReleaser 打包规范（CLI）](goreleaser-packaging-spec-cli/SKILL.md)                                            | 通用规范的 CLI 子集：linux / darwin / windows 各 amd64、arm64 共 6 个组合；只出归档与 `SHA256SUMS`，按 OS 分条目构建。                   |
| [GoReleaser 打包规范（含 fpk）](goreleaser-packaging-spec-with-fpk/SKILL.md)                                    | 在通用打包规范基础上增加 fpk（fnOS）格式的产物命名、manifest 版本换算与校验规则；apk 部分的规则与通用规范一致。                          |
| [GoReleaser 打包规范（仅 Linux）](goreleaser-packaging-spec-linux-only/SKILL.md)                                | 通用规范的 Linux 子集：只保留 linux/amd64、linux/arm64 两个组合，覆盖归档、deb、rpm、apk、pkg.tar.zst，不含 darwin / windows。           |
| [GoReleaser 打包规范（仅 Linux CLI）](goreleaser-packaging-spec-linux-only-cli/SKILL.md)                        | 仅 Linux 的 CLI 子集：只保留 linux/amd64、linux/arm64 两个组合，只出归档与 `SHA256SUMS`，不含 darwin / windows。                         |
| [GoReleaser 打包规范（仅 Linux，含 fpk）](goreleaser-packaging-spec-linux-only-with-fpk/SKILL.md)               | 仅 Linux 的 fpk 子集：在仅 Linux 规范上增加 fpk（fnOS）格式，覆盖归档、deb、rpm、apk、pkg.tar.zst 与 fpk；不含 darwin / windows。        |
| [GoReleaser 打包规范（仅 Linux，全部架构）](goreleaser-packaging-spec-linux-all-arch/SKILL.md)                  | 仅 Linux 的全架构子集：`goarch` 覆盖 Go 工具链支持的全部 13 个 Linux 架构，覆盖归档、deb、rpm、apk、pkg.tar.zst；不含 darwin / windows。 |
| [GoReleaser 打包规范（仅 Linux，全部架构 CLI）](goreleaser-packaging-spec-linux-all-arch-cli/SKILL.md)          | 仅 Linux 全架构的 CLI 子集：`goarch` 覆盖全部 13 个 Linux 架构，只出归档与 `SHA256SUMS`，不含 darwin / windows。                         |
| [GoReleaser 打包规范（仅 Linux，全部架构，含 ipk）](goreleaser-packaging-spec-linux-all-arch-with-ipk/SKILL.md) | 全架构变体再增加 ipk（opkg）：`goarch` 覆盖全部 13 个 Linux 架构，覆盖归档、deb、rpm、apk、pkg.tar.zst 与 ipk；不含 darwin / windows。   |
| [GoReleaser 打包规范（不含 Linux）](goreleaser-packaging-spec-non-linux/SKILL.md)                               | 通用规范的桌面子集：只保留 darwin、windows 四个组合，覆盖归档；无 `nfpms`、无 Linux 版本分叉。                                           |
| [GoReleaser 打包规范（OpenWrt）](goreleaser-packaging-spec-openwrt/SKILL.md)                                    | OpenWrt 子集：Linux 包格式只留 apk 并新增 ipk（opkg），另有通用归档；去掉 deb / rpm / pkg.tar.zst 与 darwin / windows。                  |
| [Wails3 + GoReleaser 打包规范](goreleaser-packaging-spec-wails3/SKILL.md)                                       | 面向 Wails v3 + Wake 桌面应用：Wake 构建并发布安装包，GoReleaser 复制安装包、把升级器载荷打成 tar.gz / zip 并生成 `SHA256SUMS`。         |
| [Renovate 配置规范](renovate-config-spec/SKILL.md)                                                              | 面向 `.github/renovate.json5`：按运行方式决定 Merge Confidence 徽章策略，固定面板文案与标签，按技术栈选择 manager 与 packageRules。      |
| [GitHub CI 模板脚本 Action 使用](github-ci-templates-action-use/SKILL.md)                                       | 在 GitHub Actions 中使用 `dtapps/ci-templates` Action 复制 CI 模板脚本，按 `with` 分组选择，版本由 `uses` 的 ref 固定。                  |
| [工作流缓存规范](workflow-cache-spec/SKILL.md)                                                                  | 按工具选择缓存项，缓存目录由工具自身给出，`key` 以系统开头并含锁文件 hash；覆盖 Go、pnpm、npm、golangci-lint 及其它生态。                |
