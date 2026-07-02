# Stage 1: extract Mimer client library from the official server image
FROM mimersql/mimersql_v11.0 AS mimer-libs

# Stage 2: build the Crystal app
FROM crystallang/crystal:latest AS builder

# Copy Mimer client library and headers from the server image.
# Adjust paths below if your Mimer image installs them elsewhere.
COPY --from=mimer-libs /usr/local/lib/libmimerapi.so /usr/local/lib/
COPY --from=mimer-libs /usr/local/include/mimerapi.h /usr/local/include/
RUN ldconfig

WORKDIR /app

# Install shard dependencies before copying source (better layer caching)
COPY shard.yml shard.lock ./
RUN shards install --without-development

COPY src/ ./src/
COPY public/ ./public/

RUN crystal build src/main.cr \
      --release \
      -Dpreview_mt \
      -o /app/demo

# Stage 3: minimal runtime image
FROM debian:bookworm-slim

COPY --from=mimer-libs /usr/local/lib/libmimerapi.so /usr/local/lib/
RUN ldconfig

WORKDIR /app
COPY --from=builder /app/demo .
COPY --from=builder /app/public ./public/

ENV PORT=3000
EXPOSE 3000

CMD ["/app/demo"]
