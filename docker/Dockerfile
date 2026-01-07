FROM --platform=$BUILDPLATFORM debian:bookworm-slim AS downloader
ARG TARGETARCH
RUN apt-get update && apt-get install -y curl
RUN GOST_VERSION=$(curl -s https://api.github.com/repos/go-gost/gost/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' | sed 's/^v//') && \
    if [ "$TARGETARCH" = "amd64" ]; then ARCH="linux_amd64"; elif [ "$TARGETARCH" = "arm64" ]; then ARCH="linux_arm64"; fi && \
    URL="https://github.com/go-gost/gost/releases/download/v${GOST_VERSION}/gost_${GOST_VERSION}_${ARCH}.tar.gz" && \
    curl -L "$URL" -o gost.tar.gz && \
    tar -xzf gost.tar.gz gost && \
    mv gost /usr/bin/gost

FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    gnupg \
    dbus \
    socat \
    procps \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg | gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ bookworm main" | tee /etc/apt/sources.list.d/cloudflare-client.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends cloudflare-warp \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

COPY --from=downloader /usr/bin/gost /usr/bin/gost

RUN mkdir -p /var/lib/cloudflare-warp /root/.local/share/warp \
    && echo -n 'yes' > /root/.local/share/warp/accepted-tos.txt

COPY docker/entrypoint.sh /entrypoint.sh
COPY docker/healthcheck.sh /healthcheck.sh
RUN chmod +x /entrypoint.sh /healthcheck.sh

ENV HTTP_PORT=1080 \
    SOCKS_PORT=1081 \
    WARP_LOCAL_PROXY_PORT=40000

HEALTHCHECK --interval=30s --timeout=5s --start-period=45s CMD /healthcheck.sh

ENTRYPOINT ["/entrypoint.sh"]
