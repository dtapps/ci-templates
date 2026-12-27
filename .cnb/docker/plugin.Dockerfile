# 发布镜像模板：编译阶段在构建机原生架构（BUILDPLATFORM）执行并按 TARGETARCH 交叉编译，
# 运行阶段只放二进制；构建时由流水线下载为仓库的 .cnb/docker/plugin.Dockerfile。
FROM --platform=$BUILDPLATFORM docker.cnb.cool/dtapp/golang:1.28rc1 AS builder
ARG TARGETOS=linux
ARG TARGETARCH
ARG TARGETVARIANT
ARG PLUGIN_NAME
WORKDIR /app
COPY go.mod ./
COPY . ./
RUN CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} GOARM=${TARGETVARIANT#v} go build -ldflags="-s -w" -o "${PLUGIN_NAME}" .

# 第二阶段：极简运行镜像
FROM docker.cnb.cool/dtapp/alpine:3.25.0
ARG PLUGIN_NAME
COPY --from=builder /app/${PLUGIN_NAME} /app
ENTRYPOINT ["/app"]
