#!/bin/bash
# Run at every boot by systemd/seek-simplevm.service: apply the current sub-path,
# drop cached pages if it changed, start the stack.
set -uo pipefail
. "$(dirname "$0")/common.sh"

subpath="$("$REPO_DIR/scripts/apply_subpath.sh")"; rc=$?
case $rc in
  0) log "sub-path unchanged: $subpath" ;;
  3) log "sub-path changed to $subpath, clearing cached pages"
     "${DOCKER[@]}" run --rm -v seek-cache:/cache alpine sh -c 'rm -rf /cache/*' ;;
  *) log "could not determine the sub-path, starting with the previous one"; ;;
esac
compose up -d
