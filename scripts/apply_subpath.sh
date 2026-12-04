#!/bin/bash
# Reads the sub-path SimpleVM assigned to this VM and writes it to compose/.env.
# Prints the sub-path. Exit code 0 = unchanged, 3 = changed (callers may react), 1 = error.
# Runs at setup and at every boot (systemd/seek-simplevm.service), so a VM started
# from a snapshot picks up its new sub-path.
set -euo pipefail
. "$(dirname "$0")/common.sh"

new="$("$REPO_DIR/scripts/get_subpath.sh")"
old="$(env_get SEEK_SUBPATH)"
env_set SEEK_SUBPATH "$new"
[ -n "$(env_get PUMA_WORKERS_NUM)" ] || env_set PUMA_WORKERS_NUM 2
echo "$new"
[ "$new" = "$old" ] || exit 3
