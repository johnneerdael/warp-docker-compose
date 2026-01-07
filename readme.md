# WARP Docker Compose

Optimized, lightweight Cloudflare WARP proxy (HTTP & SOCKS5) designed for Stremio addons and similar applications.

## Features

- **Lightweight**: Built on Debian Bookworm Slim with a minimal footprint.
- **Dual Proxy**: Exposes both HTTP and SOCKS5 proxies.
- **Auto-healing**: Includes a registration retry loop and health checks.
- **Multi-arch**: Supports both `amd64` and `arm64` (Raspberry Pi, Apple Silicon, etc.).
- **Easy Deployment**: Single `docker-compose.yml` with environment variable configuration.

## Quick Start

1. **Clone the repository**:
   ```bash
   git clone https://github.com/johnneerdael/warp-docker-compose.git
   cd warp-docker-compose
   ```

2. **Configure environment variables**:
   ```bash
   cp .env.example .env
   # Edit .env if you want to change default ports (1080 for HTTP, 1081 for SOCKS5)
   ```

3. **Deploy**:
   ```bash
   docker compose up -d
   ```

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `HTTP_PORT` | `1080` | Port for the HTTP proxy |
| `SOCKS_PORT` | `1081` | Port for the SOCKS5 proxy |
| `WARP_LOCAL_PROXY_PORT` | `40000` | Internal WARP proxy port |
| `WARP_LICENSE_KEY` | (optional) | Your WARP+ license key |
| `TZ` | `Etc/UTC` | Container timezone |

## Usage with Stremio Addons

Most Stremio addons support proxy configuration via environment variables or a configuration page.

- **HTTP Proxy**: `http://<your-ip>:1080`
- **SOCKS5 Proxy**: `socks5h://<your-ip>:1081` (The `h` indicates remote DNS resolution, which is recommended)

## Troubleshooting

### `/dev/net/tun` Permission Denied

Ensure your `docker-compose.yml` includes the following (already present by default):

```yaml
cap_add:
  - NET_ADMIN
devices:
  - /dev/net/tun:/dev/net/tun
device_cgroup_rules:
  - 'c 10:200 rwm'
```

### Registration Failures

The container includes an automatic retry loop. Check the logs if it seems stuck:
```bash
docker compose logs -f warp
```

### Stremio Addon Specifics

If an addon is not working through the proxy:
1. Verify the proxy is working from your host:
   ```bash
   curl -x http://localhost:1080 https://www.cloudflare.com/cdn-cgi/trace
   ```
2. Ensure the addon is configured to use the proxy for outgoing requests.
3. Check for UDP requirements; WARP proxy mode only supports TCP.

## Credits

Based on the [warpod](https://github.com/deepwn/warpod) implementation by deepwn.
