#!/bin/bash
# Run at every boot by systemd/seek-simplevm.service: wait for fresh SimpleVM metadata,
# apply the current sub-path, drop cached pages if it changed, start the stack.
set -uo pipefail
. "$(dirname "$0")/common.sh"

# A VM started from a snapshot still carries the old metadata.json. The SimpleVM timer
# refreshes it every 5 minutes; fetch it ourselves and retry until the fetch succeeds
# (exit 0 = fetched and saved) or the network stays unavailable for too long.
refresh=""
for f in /etc/simplevm/utils/get_metadata.sh /etc/simplevm/get_metadata.sh; do
  [ -f "$f" ] && { refresh="$f"; break; }
done
if [ -n "$refresh" ]; then
  waited=0; max="${METADATA_WAIT:-600}"
  until sudo -n bash "$refresh" >/dev/null 2>&1; do
    if [ "$waited" -ge "$max" ]; then
      log "metadata refresh did not succeed within ${max}s, using the stored sub-path"
      break
    fi
    sleep 15; waited=$((waited + 15))
  done
  [ "$waited" -lt "$max" ] && log "metadata refreshed after ${waited}s"
else
  log "no SimpleVM metadata script found, using the stored sub-path"
fi

subpath="$("$REPO_DIR/scripts/apply_subpath.sh")"; rc=$?
case $rc in
  0) log "sub-path unchanged: $subpath" ;;
  3) log "sub-path changed to $subpath, clearing cached pages"
     "${DOCKER[@]}" run --rm -v seek-cache:/cache alpine sh -c 'rm -rf /cache/*' ;;
  *) log "could not determine the sub-path, starting with the previous one" ;;
esac
compose up -d
