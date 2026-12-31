FROM golang:1.27-alpine AS compilation
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
ARG VERSION=dev
RUN CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -X main.version=${VERSION}" -o /api ./cmd/api

FROM alpine:3.25
RUN adduser -D -u 10001 app && install -d -o app /medias
ENV DOSSIER_MEDIAS=/medias
USER app
COPY --from=compilation /api /usr/local/bin/api
EXPOSE 8080
HEALTHCHECK --interval=15s --timeout=5s --start-period=10s CMD ["api", "sante"]
ENTRYPOINT ["api"]
CMD ["servir"]
