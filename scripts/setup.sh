#!/bin/bash
# Sets up SEEK on a SimpleVM "webservice" VM: reads the sub-path from the VM
# metadata, starts the Docker Compose stack, seeds the example data and
# optionally imports a FAIRDOMHub investigation.
#
# Usage, on the VM:
#   git clone https://github.com/whomingbird/seek-simplevm.git
#   seek-simplevm/scripts/setup.sh
#
# Environment (all optional):
#   SEEK_SUBPATH            override the sub-path from the metadata, e.g. /name_100
#   IMPORT_INVESTIGATION    FAIRDOMHub investigation id to import (default 658; empty = skip)
#
# Run once on a fresh VM. Re-running seeds and imports a second time.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE_DIR="$REPO_DIR/compose"
cd "$COMPOSE_DIR"

echo "Reading the SimpleVM sub-path"
SEEK_SUBPATH="$("$REPO_DIR/scripts/get_subpath.sh")"
echo "SEEK_SUBPATH=$SEEK_SUBPATH" > .env
echo "SEEK will run under $SEEK_SUBPATH"

echo "Creating docker volumes for SEEK"
for v in seek-filestore seek-mysql-db seek-solr-data seek-cache; do
  docker volume create --name="$v" >/dev/null
done

echo "Starting SEEK containers"
docker compose up -d

echo "Waiting for SEEK to be ready (assets are compiled first, several minutes)"
until docker logs seek 2>&1 | grep -q "Listening on"; do
  sleep 5
done
echo "SEEK is ready"

echo "Seeding the example data (accounts admin/adminadmin and guest/guestguest)"
docker compose exec seek bundle exec rake db:seed:example_data

INVESTIGATION="${IMPORT_INVESTIGATION-658}"
if [ -n "$INVESTIGATION" ]; then
  echo "Importing FAIRDOMHub investigation $INVESTIGATION"
  (cd "$REPO_DIR/seed" && python3 import_investigation.py)
fi

echo
echo "Done. Open the webservice URL shown in the SimpleVM portal, with a trailing slash:"
echo "  https://simplevm-proxy-prod.denbi.dkfz.de${SEEK_SUBPATH}/"
echo "Log in as admin / adminadmin and change the password before making the instance public."
