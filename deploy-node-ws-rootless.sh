#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=https://github.com/chenlee86/node-ws.git
revision=ad6516164abd57f320f0df8b3ff5204dadfbfc7d
base=${NODE_WS_DIR:-$HOME/.local/share/node-ws}
mkdir -p "$base"
base=$(cd "$base" && pwd -P)
app="$base/source"
config="$base/settings.env"
pidfile="$base/server.pid"
log="$base/server.log"

die() { printf '%s\n' "$*" >&2; exit 1; }

running() {
    [[ -f "$pidfile" ]] || return 1
    read -r pid < "$pidfile" || return 1
    [[ "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
    local args
    args=$(ps -p "$pid" -o args= 2>/dev/null) || return 1
    [[ "$args" == *"$app/index.js" ]]
}

start() {
    [[ -f "$config" && -f "$app/index.js" ]] || die 'Run deploy first.'
    if running; then printf 'Already running (PID %s).\n' "$pid"; return; fi
    # Reuse credentials across restarts and disable optional third-party integrations.
    source "$config"
    if curl -s --noproxy '*' --max-time 2 -o /dev/null "http://127.0.0.1:$PORT/"; then
        die "Port $PORT already has an HTTP listener."
    fi
    (
        cd "$app"
        unset AUTO_ACCESS NEZHA_SERVER NEZHA_PORT NEZHA_KEY
        export PORT DOMAIN UUID WSPATH SUB_PATH
        exec nohup node "$app/index.js"
    ) </dev/null >>"$log" 2>&1 &
    printf '%s\n' "$!" > "$pidfile"
    for ((attempt=0; attempt<20; attempt++)); do
        if running && curl -fsS --noproxy '*' --max-time 2 -o /dev/null "http://127.0.0.1:$PORT/"; then
            printf 'Running on port %s. Settings: %s\nLog: %s\n' "$PORT" "$config" "$log"
            return
        fi
        sleep 0.5
    done
    stop
    die "Startup check failed. See $log"
}

stop() {
    if running; then
        kill "$pid"
        for ((attempt=0; attempt<20; attempt++)); do
            running || break
            sleep 0.2
        done
        running && die "PID $pid did not stop. Check $log"
    fi
    rm -f -- "$pidfile"
}

case "${1:-deploy}" in
    deploy)
        for tool in git node npm curl nohup ps; do
            command -v "$tool" >/dev/null || die "Missing prerequisite: $tool"
        done
        node -e 'process.exit(Number(process.versions.node.split(".")[0]) < 22 ? 1 : 0)' || die 'Use Node.js 22 or newer.'
        if [[ ! -f "$config" ]]; then
            PORT=${PORT:-8080}
            DOMAIN=${DOMAIN:-}
            [[ "$PORT" =~ ^[1-9][0-9]{3,4}$ ]] && ((PORT >= 1024 && PORT <= 65535)) || die 'PORT must be between 1024 and 65535.'
            [[ -z "$DOMAIN" || "$DOMAIN" =~ ^[a-zA-Z0-9.-]+$ ]] || die 'DOMAIN must be a hostname without a scheme or port.'
        fi
        if [[ ! -f "$app/index.js" ]]; then
            stage=$(mktemp -d "$base/source.XXXXXX")
            trap 'rm -rf -- "$stage"' EXIT
            git -C "$stage" init -q
            git -C "$stage" fetch -q --depth 1 "$repo" "$revision"
            git -C "$stage" checkout -q --detach FETCH_HEAD
            (cd "$stage" && npm install --omit=dev --ignore-scripts --no-audit --no-fund)
            [[ ! -e "$app" ]] || die "Deployment path already exists: $app"
            mv -T -- "$stage" "$app"
            trap - EXIT
        fi
        if [[ ! -f "$config" ]]; then
            UUID=$(node -p 'require("node:crypto").randomUUID()')
            token=$(node -p 'require("node:crypto").randomBytes(18).toString("hex")')
            printf 'PORT=%q\nDOMAIN=%q\nUUID=%q\nWSPATH=%q\nSUB_PATH=%q\n' \
                "$PORT" "$DOMAIN" "$UUID" "ws-$UUID" "sub-$token" > "$config"
        fi
        start
        ;;
    start) start ;;
    stop) stop ;;
    restart) stop; start ;;
    status) if running; then printf 'Running (PID %s).\n' "$pid"; else printf 'Stopped.\n'; exit 1; fi ;;
    *) die "Usage: bash $0 [deploy|start|stop|restart|status]" ;;
esac
