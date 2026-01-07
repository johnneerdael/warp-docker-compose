---
date: 2026-01-07T17:32:57+01:00
topic: "Optimized WARP Docker Compose for Stremio Addons"
tags: [research, docker, warp, cloudflare, proxy, stremio, optimization]
last_updated: 2026-01-07
---

# Research: Optimized WARP Docker Compose for Stremio Addons

## Ticket Synopsis

Create an optimized, lightweight Docker container and docker-compose setup for running Cloudflare WARP as an HTTP and SOCKS5 proxy for Stremio addons. Key requirements:
- Free WARP in proxy mode
- Ports: 1080 (HTTP), 1081 (SOCKS5)
- No proxy authentication, IPv4 only
- Auto-reconnect/heal with health checks
- Multi-arch builds (amd64 + arm64)
- Minimal resource footprint
- GitHub Actions CI/CD to GHCR

## Summary

Research confirms the optimal approach is to use **Debian-slim base image** with the official Cloudflare WARP client, **gost** for dual HTTP/SOCKS5 proxy exposure, and standard GitHub Actions multi-arch build patterns. Alpine Linux is not viable due to glibc requirements. The warpod implementation provides a solid baseline that can be optimized.

### Key Decisions from Research

| Decision | Rationale |
|----------|-----------|
| Debian-slim base | Official WARP requires glibc; Alpine (musl) incompatible |
| Keep gost proxy | Best option for dual HTTP+SOCKS5 from single binary |
| Use socat fallback | For exposing localhost-bound WARP proxy externally |
| Retry registration loop | Standard pattern across all working implementations |
| Persist /var/lib/cloudflare-warp | Skip re-registration on container restart |
| enable-always-on | Built-in auto-reconnect behavior |

## Detailed Findings

### 1. Warpod Implementation Analysis (Baseline)

**Repository**: https://github.com/deepwn/warpod

**Dockerfile Structure**:
```dockerfile
FROM ubuntu:22.04

# Install deps
RUN apt-get update && apt-get -y install curl gnupg2 dbus

# Install WARP from official Cloudflare repo
RUN curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg | gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ jammy main" | tee /etc/apt/sources.list.d/cloudflare-client.list \
    && apt-get update && apt-get -y install cloudflare-warp

# Uses bundled gost binary for proxy exposure
COPY gost /usr/bin/gost
```

**Key Components**:
- Base: Ubuntu 22.04 (can optimize to debian:bookworm-slim)
- Proxy: gost binary for HTTP/SOCKS5
- Registration: Retry loop pattern
- Process management: Shell script entrypoint

**Optimization Opportunities**:
1. Switch to `debian:bookworm-slim` (~30% smaller)
2. Remove unused packages after install
3. Multi-stage build for smaller final image

### 2. Alternative WARP Docker Implementations

#### cmj2002/warp-docker
- **Approach**: dbus + warp-svc, NAT mode support
- **Strengths**: Good documentation on TUN device issues, device cgroup rules
- **Registration**: Conditional on `reg.json` existence
```bash
if [ ! -f /var/lib/cloudflare-warp/reg.json ]; then
    warp-cli registration new
    warp-cli --accept-tos connect
fi
```

#### aleskxyz/warp-svc
- **Approach**: supervisord for process management
- **Strengths**: Integrated healthcheck
```bash
until warp-cli --accept-tos registration new &> /dev/null; do
  echo "Wait for warp-svc to start..."
  sleep 1
done
warp-cli --accept-tos proxy port 40000
warp-cli --accept-tos mode proxy
warp-cli --accept-tos connect
```

#### seiry/docker-warp-proxy
- **Approach**: debian-slim, socat for port forwarding
- **Key insight**: WARP binds localhost only, needs socat to expose
```bash
socat TCP-LISTEN:40000,fork TCP:localhost:40001 &
exec warp-svc
```

#### kingcc/warproxy (Alternative Architecture)
- **Approach**: wgcf + wireproxy (avoids warp-svc entirely)
- **Strengths**: Works on Alpine, smaller image possible
- **Tradeoff**: Unofficial, not the Cloudflare client

### 3. WARP Registration Patterns

**Pattern 1: Retry Loop (Most Common)**
```bash
warp-svc &
until warp-cli --accept-tos registration new; do
  sleep 1
done
warp-cli --accept-tos set-mode proxy
warp-cli --accept-tos connect
```

**Pattern 2: Persistent Registration**
```bash
if [ ! -f /var/lib/cloudflare-warp/reg.json ]; then
    warp-cli registration new
fi
warp-cli connect
```

**Pattern 3: Pre-seed TOS Acceptance**
```dockerfile
RUN mkdir -p /root/.local/share/warp && \
    echo -n 'yes' > /root/.local/share/warp/accepted-tos.txt
```

### 4. WARP Proxy Mode Configuration

**CLI Commands**:
```bash
# Set proxy mode (only proxies traffic sent to localhost proxy)
warp-cli --accept-tos set-mode proxy

# Set proxy port (default 40000)
warp-cli --accept-tos set-proxy-port 40000

# Enable auto-reconnect
warp-cli --accept-tos enable-always-on

# Connect
warp-cli --accept-tos connect

# Check status
warp-cli status
```

**Important Limitations**:
- Proxy mode binds to **localhost only** (127.0.0.1)
- Need socat/gost to expose externally
- Requires MASQUE protocol (not WireGuard)
- Only HTTP filtering, no DNS/Network filtering

**Exposing Externally**:
```bash
# Option 1: socat
socat TCP-LISTEN:1080,fork,bind=0.0.0.0 TCP:127.0.0.1:40000

# Option 2: gost (preferred - supports both HTTP and SOCKS5)
gost -L http://:1080 -L socks5://:1081 -F socks5://127.0.0.1:40000
```

### 5. Base Image Analysis: Alpine vs Debian

**Cloudflare WARP Requirements**:
- Official package requires **glibc** (Debian/Ubuntu)
- Alpine uses **musl** - incompatible with official client
- No official Alpine package exists

**Options**:

| Option | Base | Size | Compatibility |
|--------|------|------|---------------|
| Ubuntu 22.04 | ~77MB | Works | Full official support |
| Debian Bookworm Slim | ~52MB | Works | Full official support |
| Alpine + glibc hack | ~15MB | Fragile | Not recommended |
| Alpine + wgcf/wireproxy | ~30MB | Works | Unofficial alternative |

**Recommendation**: Use `debian:bookworm-slim` for smallest official-client-compatible image.

### 6. Lightweight Proxy Comparison

| Proxy | Type | Size | Memory | Notes |
|-------|------|------|--------|-------|
| tinyproxy | HTTP only | ~2MB | ~2MB RAM | Cannot do SOCKS5 |
| microsocks | SOCKS5 only | ~20KB | Minimal | Cannot do HTTP |
| dante | SOCKS5 | ~5MB | ~10MB RAM | Complex config |
| gost | HTTP+SOCKS5 | ~15MB | ~10MB RAM | Single binary, flexible |
| socat | Port forward | ~400KB | Minimal | Not a proxy, just forwards |

**Recommendation**: Keep **gost** - it's the only single-binary solution for dual HTTP+SOCKS5 that can chain to WARP's SOCKS5 proxy.

### 7. GitHub Actions GHCR Multi-arch Pattern

**Complete Workflow**:
```yaml
name: Build and Push

on:
  push:
    branches: [main]

jobs:
  docker:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: write
    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Set up QEMU
        uses: docker/setup-qemu-action@v3

      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3

      - name: Login to GHCR
        uses: docker/login-action@v3
        with:
          registry: ghcr.io
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}

      - name: Docker meta
        id: meta
        uses: docker/metadata-action@v5
        with:
          images: ghcr.io/${{ github.repository }}
          tags: |
            type=raw,value=latest
            type=sha,prefix=

      - name: Build and push
        uses: docker/build-push-action@v6
        with:
          context: .
          platforms: linux/amd64,linux/arm64
          push: true
          tags: ${{ steps.meta.outputs.tags }}
          labels: ${{ steps.meta.outputs.labels }}
          cache-from: type=gha
          cache-to: type=gha,mode=max
```

### 8. Known Issues and Solutions

| Issue | Cause | Solution |
|-------|-------|----------|
| TUN device permission denied | Missing device cgroup rule | Add `device_cgroup_rules: ['c 10:200 rwm']` |
| Registration fails on first start | warp-svc not ready | Retry loop with sleep |
| Proxy not accessible from host | WARP binds localhost | Use gost/socat to expose |
| Connection drops not recovered | No auto-reconnect | Enable `always-on` mode |
| IPv6 issues | IPv6 routing conflicts | Disable IPv6 via sysctl |

## Architecture Insights

### Recommended Container Architecture

```
┌─────────────────────────────────────────────┐
│              Container                       │
│  ┌─────────────────────────────────────┐    │
│  │         entrypoint.sh               │    │
│  │  1. Create /dev/net/tun if needed   │    │
│  │  2. Start dbus-daemon               │    │
│  │  3. Start warp-svc (background)     │    │
│  │  4. Retry registration loop         │    │
│  │  5. Configure proxy mode            │    │
│  │  6. Enable always-on                │    │
│  │  7. Connect                         │    │
│  │  8. Start gost (foreground)         │    │
│  └─────────────────────────────────────┘    │
│                                              │
│  ┌──────────┐    ┌──────────┐               │
│  │ warp-svc │───▶│ :40000   │ (localhost)   │
│  └──────────┘    └──────────┘               │
│                       │                      │
│                       ▼                      │
│  ┌──────────────────────────────────┐       │
│  │             gost                  │       │
│  │  -L http://:1080                 │       │
│  │  -L socks5://:1081               │       │
│  │  -F socks5://127.0.0.1:40000     │       │
│  └──────────────────────────────────┘       │
│              │              │                │
└──────────────┼──────────────┼────────────────┘
               │              │
         :1080 (HTTP)   :1081 (SOCKS5)
```

### Minimal docker-compose.yml

```yaml
services:
  warp:
    image: ghcr.io/johnneerdael/warp-docker-compose:latest
    container_name: warp
    restart: unless-stopped
    environment:
      - WARP_LICENSE_KEY=  # Optional for WARP+
    ports:
      - "1080:1080"  # HTTP proxy
      - "1081:1081"  # SOCKS5 proxy
    volumes:
      - warp_data:/var/lib/cloudflare-warp
    cap_add:
      - NET_ADMIN
    devices:
      - /dev/net/tun:/dev/net/tun
    device_cgroup_rules:
      - 'c 10:200 rwm'
    sysctls:
      - net.ipv4.conf.all.src_valid_mark=1

volumes:
  warp_data:
```

## Open Questions

1. **Image size target**: Current warpod is ~300MB. Can we get to <150MB with debian-slim + cleanup?
2. **gost alternatives**: Is there a smaller dual-protocol proxy we missed?
3. **Health check implementation**: Use `warp-cli status` or actually test proxy connectivity?
4. **Stremio-specific issues**: Need to document any addon-specific proxy configuration

## Next Steps for Implementation

1. Create optimized Dockerfile based on debian:bookworm-slim
2. Write entrypoint.sh with registration retry loop
3. Configure gost for HTTP:1080 + SOCKS5:1081
4. Add health check script
5. Create GitHub Actions workflow for multi-arch builds
6. Write simplified README with quick start
7. Create .env.example with defaults
8. Test with Stremio addons

## References

- Warpod: https://github.com/deepwn/warpod
- cmj2002/warp-docker: https://github.com/cmj2002/warp-docker
- aleskxyz/warp-svc: https://github.com/aleskxyz/warp-svc
- seiry/docker-warp-proxy: https://github.com/seiry/docker-warp-proxy
- Cloudflare WARP Docs: https://developers.cloudflare.com/warp-client/
- Cloudflare WARP Modes: https://developers.cloudflare.com/cloudflare-one/connections/connect-devices/warp/configure-warp/warp-modes/
- Docker Multi-arch Builds: https://docs.docker.com/build/ci/github-actions/multi-platform/
- gost proxy: https://github.com/ginuerzh/gost
