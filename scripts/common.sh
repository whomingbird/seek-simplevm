# Shared helpers, sourced by the other scripts. Not meant to be run directly.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_DIR="$REPO_DIR/compose"
ENV_FILE="$COMPOSE_DIR/.env"
STATE_DIR="$COMPOSE_DIR/.state"      # markers and generated secrets, never committed
PUBLIC_HOST="${SEEK_PUBLIC_HOST:-https://simplevm-proxy-prod.denbi.dkfz.de}"

log()  { echo "[$(date '+%H:%M:%S')] $*"; }
die()  { echo "ERROR: $*" >&2; exit 1; }

# docker without sudo if the user is in the docker group, with sudo otherwise
if docker info >/dev/null 2>&1; then DOCKER=(docker)
elif sudo -n docker info >/dev/null 2>&1; then DOCKER=(sudo docker)
else DOCKER=(docker); fi
compose() { "${DOCKER[@]}" compose --project-directory "$COMPOSE_DIR" "$@"; }

# read a variable from the .env file; empty if missing
env_get() { [ -f "$ENV_FILE" ] && sed -n "s/^$1=//p" "$ENV_FILE" | head -n1 || true; }

# set (or add) a variable in the .env file (portable: no sed -i)
env_set() {
  touch "$ENV_FILE"
  { grep -v "^$1=" "$ENV_FILE" || true; echo "$1=$2"; } > "$ENV_FILE.tmp" && mv "$ENV_FILE.tmp" "$ENV_FILE"
}
