---
type: feature
priority: high
created: 2026-01-07T16:47:00Z
created_by: Sisyphus
status: completed
tags: [docker, warp, proxy, cloudflare, stremio, optimization]
keywords: [warpod, warp-docker, cloudflare-warp, tinyproxy, microsocks, gost, alpine, docker-compose, ghcr, socks5, http-proxy]
patterns: [warp-registration, proxy-chaining, health-checks, minimal-docker, github-actions-ghcr, env-config]
---

# FEATURE-001: Optimized WARP Docker Compose for Stremio Addons

## Description
Create an optimized, lightweight Docker container and docker-compose setup for running Cloudflare WARP as an HTTP and SOCKS5 proxy, specifically designed for applications like Stremio addons. The solution should address the auto-registration failures present in existing warp-docker implementations and provide a dramatically simplified deployment experience.

## Context
- Current solution uses `ghcr.io/deepwn/warpod:latest` which works but may not be optimal
- Existing `warp-docker` implementations have auto-registration failures
- Target use case: Stremio addons and similar applications requiring WARP proxy
- New repository: `github.com/johnneerdael/warp-docker-compose`
- Need automated GHCR image builds on each commit/push

### Current Production Compose (Reference)
```yaml
services:
  warp:
    device_cgroup_rules:
      - 'c 10:200 rwm'
    image: ghcr.io/deepwn/warpod:latest
    container_name: warp
    hostname: warp
    restart: unless-stopped
    env_file:
      - .env.warp
    ports:
      - "1008:1080"
      - "1081:1081"
    networks:
      - aiostreams
    volumes:
      - ./warp_data:/var/lib/cloudflare-warp
      - ./mdm.xml.example:/var/lib/cloudflare-warp/mdm.xml.example
    cap_add:
      - NET_ADMIN
    sysctls:
      - net.ipv6.conf.all.disable_ipv6=0
      - net.ipv4.conf.all.src_valid_mark=1
    devices:
      - /dev/net/tun:/dev/net/tun
```

## Requirements

### Functional Requirements
- [ ] WARP client registers and connects automatically on container start
- [ ] Expose HTTP proxy (default port 8080)
- [ ] Expose SOCKS5 proxy (default port 1080)
- [ ] Support configuration via environment variables only
- [ ] Auto-reconnect on WARP disconnection
- [ ] Health check endpoint/mechanism for container orchestration
- [ ] Persistent WARP registration across container restarts

### Non-Functional Requirements
- [ ] Minimal container image size (investigate Alpine base, tinyproxy alternatives)
- [ ] Low memory footprint (target: <100MB RAM)
- [ ] Low CPU usage when idle
- [ ] Fast startup time
- [ ] Multi-architecture support (amd64 primary, arm64 secondary)

### CI/CD Requirements
- [ ] GitHub Actions workflow for automated builds
- [ ] Push to GHCR on every commit to main
- [ ] Image tagging: `latest` + git SHA
- [ ] Multi-arch manifest support

### Documentation Requirements
- [ ] Simple README with quick start
- [ ] Example `.env` file with sensible defaults
- [ ] Environment variable reference
- [ ] Troubleshooting section for common issues
- [ ] Stremio addon integration notes

## Current State
- Using third-party `warpod` image
- Complex configuration with multiple volumes
- No dedicated repository or CI/CD
- Documentation scattered

## Desired State
- Custom optimized Docker image published to `ghcr.io/johnneerdael/warp-docker-compose`
- Single `docker-compose.yml` for deployment
- Environment-variable-only configuration
- Comprehensive but simple documentation
- Automated CI/CD pipeline
- Reliable auto-registration

## Research Context

### Keywords to Search
- `warpod` - Analyze current base image implementation
- `warp-docker` - Study alternative implementations and their registration issues
- `cloudflare-warp debian` - Official package dependencies
- `cloudflare-warp alpine` - Minimal image possibilities
- `tinyproxy` - Lightweight HTTP proxy (<2MB)
- `microsocks` - Minimal SOCKS5 proxy
- `gost` - Go-based multi-protocol proxy
- `dante-server` - Traditional SOCKS5 option
- `warp-cli register` - Registration command flow
- `warp-cli --accept-tos` - TOS acceptance automation
- `ghcr.io github actions` - Container registry workflow patterns

### Patterns to Investigate
- **WARP Registration Flow**: How do warpod/warp-docker handle `warp-cli register`? What causes failures?
- **Proxy Chaining**: WARP → localhost → tinyproxy/SOCKS5 proxy chain setup
- **Entrypoint Scripts**: Initialization, registration, proxy startup sequence
- **Health Checks**: `warp-cli status` polling, proxy connectivity tests
- **Minimal Docker Images**: Alpine vs Debian slim for WARP compatibility
- **Multi-stage Builds**: Reduce final image size
- **GitHub Actions GHCR**: `docker/build-push-action` with multi-arch

### Key Decisions Made
| Decision | Rationale |
|----------|-----------|
| Docker Compose only installation | Simplicity per user request |
| HTTP + SOCKS5 dual proxy | Maximum compatibility with various clients |
| GHCR registry | GitHub-native, free for public repos, no Docker Hub rate limits |
| Environment variable config | No file mounting complexity, easy k8s/compose portability |
| Investigate lightweight alternatives | User requested optimization research |
| No Zero Trust/Teams support | Standard WARP mode sufficient for use case |

### Open Questions for Research
1. Can WARP run on Alpine Linux or does it require Debian/Ubuntu?
2. What's the minimum viable proxy setup (tinyproxy vs microsocks vs built-in)?
3. What causes warp-docker registration failures?
4. Can we reduce the required capabilities (NET_ADMIN, TUN device)?
5. What's the smallest working image size achievable?

## Success Criteria

### Automated Verification
- [ ] `docker compose up -d` starts container successfully
- [ ] Container health check passes within 60 seconds
- [ ] HTTP proxy responds on configured port
- [ ] SOCKS5 proxy responds on configured port
- [ ] Traffic routes through Cloudflare (verify via IP check)
- [ ] GitHub Actions builds and pushes image successfully
- [ ] Multi-arch image manifest created

### Manual Verification
- [ ] Fresh deployment works without manual intervention
- [ ] Container survives `docker restart`
- [ ] WARP reconnects after network interruption
- [ ] Stremio addon works through proxy
- [ ] Documentation is clear and complete
- [ ] Image size is smaller than warpod baseline

## Related Information
- warpod repository: https://github.com/deepwn/warpod
- warp-docker implementations: Various GitHub repos
- Cloudflare WARP docs: https://developers.cloudflare.com/warp-client/
- tinyproxy: https://tinyproxy.github.io/

## Notes
- Consider using `s6-overlay` for process supervision if multiple processes needed
- Research if `warp-svc` can run without systemd
- Investigate `--mode proxy` vs `--mode warp` for WARP client
- May need to handle license acceptance via environment variable

## Confirmed Requirements (User Validated)
- Free WARP mode (not WARP+ or Teams) ✓
- WARP proxy mode (not full tunnel) ✓
- Ports: 1080 (HTTP), 1081 (SOCKS5) ✓
- No proxy authentication ✓
- IPv4 only ✓
- Target: minimal resources possible ✓
- Auto-reconnect/heal: required ✓
- Health check endpoints: required ✓
- Multi-arch builds: required (amd64 + arm64) ✓
- Image tags: `latest` + commit SHA ✓
- Include Stremio addon troubleshooting ✓
- Include `.env.example` with sensible defaults ✓
- Baseline: warpod (better docs than warp-docker, working registration) ✓
