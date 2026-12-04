#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
RUNTIME="$ROOT/runtime"
PAPER_DIR="$RUNTIME/paper"
VELOCITY_DIR="$RUNTIME/velocity"
PAPER_VERSION="${PAPER_VERSION:-1.21.4}"
PAPER_BUILD="${PAPER_BUILD:-latest}"
VELOCITY_VERSION="${VELOCITY_VERSION:-3.4.0}"
JAVA_OPTS_PAPER="${JAVA_OPTS_PAPER:--Xms256M -Xmx1200M}"
JAVA_OPTS_VELOCITY="${JAVA_OPTS_VELOCITY:--Xms128M -Xmx512M}"

mkdir -p "$PAPER_DIR/plugins" "$VELOCITY_DIR/plugins"

need() {
  command -v "$1" >/dev/null 2>&1 || { echo "Missing dependency: $1"; exit 1; }
}
need java
need curl
need python3

echo "== Eaglercraft Replit server bootstrap =="
java -version

download_papermc() {
  local project="$1" version="$2" output="$3"
  local api="https://fill.papermc.io/v3"
  local user_agent="eaglerserver-replit/1.0 (https://github.com/the-name-royce-was-taken/eaglerserver)"
  local builds_json build_url

  if [ "$project" = "paper" ]; then
    if [ "$PAPER_BUILD" = "latest" ]; then
      echo "Looking up latest stable Paper $version build..."
      builds_json="$(curl -fsSL -H "User-Agent: $user_agent" "$api/projects/paper/versions/$version/builds?channel=STABLE&limit=1")"
      build_url="$(printf '%s' "$builds_json" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d[0]["downloads"]["server:default"]["url"] if d else "")')"
    else
      echo "Looking up Paper $version build $PAPER_BUILD..."
      builds_json="$(curl -fsSL -H "User-Agent: $user_agent" "$api/projects/paper/versions/$version/builds/$PAPER_BUILD")"
      build_url="$(printf '%s' "$builds_json" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["downloads"]["server:default"]["url"])')"
    fi
  else
    local project_json velocity_version
    project_json="$(curl -fsSL -H "User-Agent: $user_agent" "$api/projects/velocity")"
    velocity_version="$(printf '%s' "$project_json" | python3 -c 'import json,sys; d=json.load(sys.stdin); groups=d["versions"]; print(next(iter(groups.values()))[0])')"
    echo "Looking up latest stable Velocity build ($velocity_version)..."
    builds_json="$(curl -fsSL -H "User-Agent: $user_agent" "$api/projects/velocity/versions/$velocity_version/builds?channel=STABLE&limit=1")"
    build_url="$(printf '%s' "$builds_json" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d[0]["downloads"]["server:default"]["url"] if d else "")')"
  fi

  if [ -z "$build_url" ] || [ "$build_url" = "None" ]; then
    echo "No stable $project build was found for version $version." >&2
    exit 1
  fi

  curl -fL -H "User-Agent: $user_agent" "$build_url" -o "$output"
}
if [ ! -s "$PAPER_DIR/paper.jar" ]; then
  echo "Downloading Paper $PAPER_VERSION..."
  download_papermc paper "$PAPER_VERSION" "$PAPER_DIR/paper.jar"
fi

if [ ! -s "$VELOCITY_DIR/velocity.jar" ]; then
  echo "Downloading Velocity $VELOCITY_VERSION..."
  download_papermc velocity "$VELOCITY_VERSION" "$VELOCITY_DIR/velocity.jar"
fi

download_latest_github_asset() {
  local repo="$1" match="$2" destination="$3"
  if [ -s "$destination" ]; then return; fi
  echo "Downloading $repo ($match)..."
  python3 - "$repo" "$match" "$destination" <<'PY'
import json, sys, urllib.request
repo, match, destination = sys.argv[1:]
req = urllib.request.Request(
    f"https://api.github.com/repos/{repo}/releases/latest",
    headers={"Accept": "application/vnd.github+json", "User-Agent": "replit-eaglercraft-server"}
)
with urllib.request.urlopen(req, timeout=30) as response:
    release = json.load(response)
assets = release.get("assets", [])
matches = [a for a in assets if match.lower() in a["name"].lower() and a["name"].lower().endswith(".jar")]
if not matches:
    raise SystemExit(f"No .jar asset matching {match!r} in latest release of {repo}. Check the upstream release assets.")
asset = matches[0]
req = urllib.request.Request(asset["browser_download_url"], headers={"User-Agent": "replit-eaglercraft-server"})
with urllib.request.urlopen(req, timeout=60) as response, open(destination, "wb") as output:
    output.write(response.read())
print(f"Downloaded {asset['name']} from {repo}")
PY
}

download_latest_github_asset "lax1dude/eaglerxserver" "EaglerXServer" "$VELOCITY_DIR/plugins/EaglerXServer.jar"
download_latest_github_asset "lax1dude/eaglerxserver" "EaglerXRewind" "$VELOCITY_DIR/plugins/EaglerXRewind.jar"
download_latest_github_asset "ViaVersion/ViaVersion" "ViaVersion" "$PAPER_DIR/plugins/ViaVersion.jar"
download_latest_github_asset "ViaVersion/ViaBackwards" "ViaBackwards" "$PAPER_DIR/plugins/ViaBackwards.jar"
download_latest_github_asset "ViaVersion/ViaRewind" "ViaRewind" "$PAPER_DIR/plugins/ViaRewind.jar"

# Paper configuration
cat > "$PAPER_DIR/eula.txt" <<'EOF'
eula=true
EOF

if [ ! -f "$PAPER_DIR/server.properties" ]; then
cat > "$PAPER_DIR/server.properties" <<'EOF'
server-ip=127.0.0.1
server-port=25566
online-mode=false
motd=Eaglercraft Modern Server
max-players=20
view-distance=6
simulation-distance=4
spawn-protection=0
enable-rcon=false
enable-command-block=false
EOF
fi

# Start Velocity once to generate its default files, then write a known config.
if [ ! -f "$VELOCITY_DIR/velocity.toml" ]; then
  (cd "$VELOCITY_DIR" && timeout 8s java -jar velocity.jar >/dev/null 2>&1) || true
fi

cat > "$VELOCITY_DIR/velocity.toml" <<'EOF'
config-version = "2.7"
bind = "0.0.0.0:25565"
motd = "<#09add3>Eaglercraft Replit Server"
show-max-players = 20
online-mode = false
force-key-authentication = false
prevent-client-proxy-connections = false
player-info-forwarding-mode = "none"
announce-forge = false
kick-existing-players = false
ping-passthrough = "DISABLED"
[servers]
lobby = "127.0.0.1:25566"
try = ["lobby"]
[forced-hosts]
EOF

# Velocity requires forwarding-secret file even when forwarding mode is none on some versions.
touch "$VELOCITY_DIR/forwarding.secret"

cleanup() {
  echo "Stopping server processes..."
  [ -n "${VELOCITY_PID:-}" ] && kill "$VELOCITY_PID" 2>/dev/null || true
  [ -n "${PAPER_PID:-}" ] && kill "$PAPER_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

echo "Starting Paper backend..."
(
  cd "$PAPER_DIR"
  exec java $JAVA_OPTS_PAPER -jar paper.jar --nogui
) &
PAPER_PID=$!

echo "Waiting for Paper to finish startup..."
for _ in $(seq 1 180); do
  if ! kill -0 "$PAPER_PID" 2>/dev/null; then
    echo "Paper exited before becoming ready."
    exit 1
  fi
  if grep -q "Done (" "$PAPER_DIR/logs/latest.log" 2>/dev/null; then break; fi
  sleep 2
done

if ! grep -q "Done (" "$PAPER_DIR/logs/latest.log" 2>/dev/null; then
  echo "Paper did not become ready in 6 minutes. Check runtime/paper/logs/latest.log"
  exit 1
fi

echo "Starting Velocity on 0.0.0.0:25565..."
(
  cd "$VELOCITY_DIR"
  exec java $JAVA_OPTS_VELOCITY -jar velocity.jar
) &
VELOCITY_PID=$!

wait "$VELOCITY_PID"
