# 发布镜像模板：二进制由前端 job 用 GoReleaser 交叉编译并解压到 .github/docker/bin/${TARGETARCH}/${PLUGIN_NAME}，
# 镜像构建只负责把对应架构的二进制放进极简运行镜像；构建时由 workflow 复制为调用方的 .github/docker/Dockerfile。
FROM ghcr.io/dtapps/alpine:3.25.1
ARG PLUGIN_NAME
ARG TARGETARCH
COPY .github/docker/bin/${TARGETARCH}/${PLUGIN_NAME} /app
ENTRYPOINT ["/app"]
