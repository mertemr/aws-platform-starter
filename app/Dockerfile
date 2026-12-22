# syntax=docker/dockerfile:1
# Multi-arch without QEMU: the build stage runs on the builder's own platform and Go
# cross-compiles for TARGETARCH, so an arm64 image builds as fast as an amd64 one.
FROM --platform=$BUILDPLATFORM golang:1.27.5-alpine3.24 AS build
WORKDIR /src
COPY go.mod ./
RUN go mod download
COPY *.go ./
ARG TARGETOS TARGETARCH VERSION=dev
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH \
    go build -trimpath -ldflags "-s -w -X main.version=${VERSION}" -o /out/app .

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /out/app /app
# 65532 is distroless "nonroot"; numeric so Kubernetes-style runAsNonRoot checks can verify it.
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/app"]
