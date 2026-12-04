#!/bin/bash
# Sets up SEEK on a SimpleVM "webservice" VM. Safe to run again: every step checks
# whether it was already done and skips itself.
#
#   git clone https://github.com/whomingbird/seek-simplevm.git
#   seek-simplevm/scripts/setup.sh
#
# Environment (all optional):
#   SEEK_SUBPATH          override the sub-path from the metadata, e.g. /name_100
#   IMPORT_INVESTIGATION  FAIRDOMHub investigation to import (default 658; empty = skip)
#   SEEK_PUBLIC_HOST      proxy host for the final URL (default simplevm-proxy-prod.denbi.dkfz.de)
#   READY_TIMEOUT         seconds to wait for SEEK to answer (default 1500)
set -euo pipefail
. "$(dirname "$0")/common.sh"
cd "$COMPOSE_DIR"
mkdir -p "$STATE_DIR" && chmod 700 "$STATE_DIR"

# ---------------------------------------------------------------- prerequisites
if ! command -v jq >/dev/null; then
  log "installing jq"; sudo apt-get update -qq && sudo apt-get install -y -qq jq
fi
if ! command -v docker >/dev/null; then
  log "installing docker (Ubuntu packages)"
  sudo apt-get update -qq && sudo apt-get install -y -qq docker.io docker-compose-v2
  sudo usermod -aG docker "$USER"
  DOCKER=(sudo docker)
fi
"${DOCKER[@]}" compose version >/dev/null 2>&1 || die "docker compose (v2 plugin) is not available"

# ---------------------------------------------------------------- sub-path
subpath="$("$REPO_DIR/scripts/apply_subpath.sh")" || [ $? -eq 3 ] || die "no sub-path; set SEEK_SUBPATH=/name_100"
log "SEEK will run under $subpath"

# ---------------------------------------------------------------- database passwords
if [ ! -f docker/db.env ]; then
  log "generating database passwords (compose/docker/db.env)"
  sed -e "s/^MYSQL_ROOT_PASSWORD=.*/MYSQL_ROOT_PASSWORD=$(openssl rand -hex 16)/" \
      -e "s/^MYSQL_PASSWORD=.*/MYSQL_PASSWORD=$(openssl rand -hex 16)/" docker/db.env.example > docker/db.env
  chmod 600 docker/db.env
fi

# ---------------------------------------------------------------- volumes
for v in seek-filestore seek-mysql-db seek-solr-data seek-cache; do
  "${DOCKER[@]}" volume inspect "$v" >/dev/null 2>&1 || "${DOCKER[@]}" volume create --name="$v" >/dev/null
done

# ---------------------------------------------------------------- start
log "starting the containers (first run pulls ~2 GB of images)"
compose up -d

# ---------------------------------------------------------------- wait
timeout="${READY_TIMEOUT:-1500}"; waited=0
log "waiting for SEEK (assets are compiled first, 5-10 minutes on 4 cores)"
until curl -sf -o /dev/null "http://localhost:3838${subpath}/up"; do
  if [ "$waited" -ge "$timeout" ]; then
    echo; "${DOCKER[@]}" logs --tail 30 seek
    die "SEEK did not answer within ${timeout}s; see the log above"
  fi
  sleep 10; waited=$((waited + 10))
  if [ $((waited % 60)) -eq 0 ]; then
    log "still waiting (${waited}s): $("${DOCKER[@]}" logs --tail 1 seek 2>&1 | cut -c1-100)"
  fi
done
log "SEEK is ready"

# ---------------------------------------------------------------- seed
if compose exec -T seek bundle exec rails runner 'exit(User.count > 0 ? 0 : 1)' >/dev/null 2>&1; then
  log "example data already present, skipping the seed"
else
  log "seeding the example data"
  compose exec -T seek bundle exec rake db:seed:example_data
fi

# ---------------------------------------------------------------- import (optional)
inv="${IMPORT_INVESTIGATION-658}"
if [ -z "$inv" ]; then
  log "import skipped (IMPORT_INVESTIGATION is empty)"
elif [ -f "$STATE_DIR/import_${inv}.done" ]; then
  log "investigation $inv already imported, skipping"
elif [ -f "$STATE_DIR/admin_password" ]; then
  log "admin password already changed; import would need it, skipping (set it in seed/config.json and run seed/import_investigation.py by hand)"
else
  log "importing FAIRDOMHub investigation $inv (needs network; failure does not stop the setup)"
  if (cd "$REPO_DIR/seed" && python3 -I import_investigation.py); then
    touch "$STATE_DIR/import_${inv}.done"
  else
    log "WARNING: import failed, continue without the demo investigation"
  fi
fi

# ---------------------------------------------------------------- admin password
if [ -f "$STATE_DIR/admin_password" ]; then
  log "admin password already set (see $STATE_DIR/admin_password)"
else
  log "setting a random admin password"
  pw="$(openssl rand -base64 18 | tr -d '/+=' | cut -c1-20)"
  compose exec -T -e NEW_PW="$pw" seek bundle exec rails runner \
    'u = User.find_by!(login: "admin"); u.password = u.password_confirmation = ENV.fetch("NEW_PW"); u.save!'
  (umask 077; echo "$pw" > "$STATE_DIR/admin_password")
fi

# ---------------------------------------------------------------- boot service
unit=/etc/systemd/system/seek-simplevm.service
if ! cmp -s <(sed "s|__USER__|$USER|; s|__REPO_DIR__|$REPO_DIR|" "$REPO_DIR/systemd/seek-simplevm.service") "$unit" 2>/dev/null; then
  log "installing the boot service (re-applies the sub-path and starts SEEK after a reboot)"
  sed "s|__USER__|$USER|; s|__REPO_DIR__|$REPO_DIR|" "$REPO_DIR/systemd/seek-simplevm.service" | sudo tee "$unit" >/dev/null
  sudo systemctl daemon-reload && sudo systemctl enable seek-simplevm.service >/dev/null
fi

# ---------------------------------------------------------------- summary
cat <<SUMMARY

SEEK is running.
  URL:            ${PUBLIC_HOST}${subpath}/   (keep the trailing slash)
  admin login:    admin
  admin password: $(cat "$STATE_DIR/admin_password")   (also in $STATE_DIR/admin_password)
  guest login:    guest / guestguest
Make the instance public in the SimpleVM portal only after you have noted the admin password.
SUMMARY
