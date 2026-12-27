# 发布镜像模板：二进制由 goreleaser 阶段交叉编译并解压到 .github/docker/bin/${TARGETARCH}/${PLUGIN_NAME}，
# 镜像构建只负责把对应架构的二进制放进极简运行镜像；构建时由流水线下载为仓库的 .cnb/docker/plugin.Dockerfile。
FROM docker.cnb.cool/dtapp/alpine:3.25.0
ARG PLUGIN_NAME
ARG TARGETARCH
COPY .github/docker/bin/${TARGETARCH}/${PLUGIN_NAME} /app
ENTRYPOINT ["/app"]
