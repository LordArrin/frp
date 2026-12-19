Custom Docker builds of [frp](https://github.com/fatedier/frp) — `frpc` and `frps`.

Ready-to-use images: [GitHub Packages](https://github.com/LordArrin?tab=packages) —
`ghcr.io/lordarrin/frpc`, `ghcr.io/lordarrin/frps`, `ghcr.io/lordarrin/frpc-modern`, `ghcr.io/lordarrin/frps-modern`

Docker images for personal use. All rights belong to the original [author](https://github.com/fatedier/frp).
I just made a few improvements for my own comfort: a single multi-stage Dockerfile,
`FROM scratch` runtime (no shell, no package manager), non-root user,
dashboards built from source, `npm ci --ignore-scripts`.

## Images

Optimized builds for better performance and security:

| Image | Architecture | Optimization level | Use case |
| :--- | :--- | :--- | :--- |
| `frpc` / `frps` | amd64 + arm64 | Baseline (`x86-64` / `armv8-a`) | Maximum compatibility — works on any x86_64 CPU (2003+) or ARMv8 device |
| `frpc-modern` / `frps-modern` | amd64 + arm64 | High (`x86-64-v3` / `armv8.2-a` with crypto) | Modern servers — Intel Haswell / AMD Zen+, ARM Cortex-A55 and newer |

Each image is tagged `latest` plus the upstream release version (e.g. `v0.72.1`).
Client and server are always built from the same release.

## Usage

```yaml
services:
  frps:
    image: ghcr.io/lordarrin/frps:latest
    network_mode: host
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    volumes:
      - ./frps.toml:/tmp/frp/frps.toml:ro
    restart: unless-stopped
```

For `frpc`: use `ghcr.io/lordarrin/frpc:latest` and mount `./frpc.toml:/tmp/frp/frpc.toml:ro`.
If you enable file logging, mount a writable log directory (e.g. `./log:/tmp/log/frp`).

## Minimal configs

`frps.toml`:

```toml
bindPort = 7000

auth.method = "token"
auth.token = "change-me"

# Dashboard (keep private)
webServer.addr = "0.0.0.0"
webServer.port = 7500
webServer.user = "admin"
webServer.password = "change-me"
```

`frpc.toml`:

```toml
serverAddr = "your-server.example.com"
serverPort = 7000

auth.method = "token"
auth.token = "change-me"

# Admin UI (keep private)
webServer.addr = "0.0.0.0"
webServer.port = 7400
webServer.user = "admin"
webServer.password = "change-me"

[[proxies]]
name = "ssh"
type = "tcp"
localIP = "127.0.0.1"
localPort = 22
remotePort = 6000
```