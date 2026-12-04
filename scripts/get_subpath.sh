#!/bin/bash
# Prints the sub-path SimpleVM assigned to this VM's webservice, e.g. "/seekincloud_100".
# Source: /etc/simplevm/metadata.json, field "location_url" (bare name without slash).
# Override with SEEK_SUBPATH=/name_100 in the environment. Exits 1 if nothing is found.
set -u

if [ -n "${SEEK_SUBPATH:-}" ]; then
  echo "/${SEEK_SUBPATH#/}"
  exit 0
fi

# Refresh the metadata file (a systemd timer also does this every 5 minutes).
for refresh in /etc/simplevm/utils/get_metadata.sh /etc/simplevm/get_metadata.sh; do
  if [ -x "$refresh" ] || [ -f "$refresh" ]; then
    sudo bash "$refresh" >/dev/null 2>&1 || true
    break
  fi
done

location_url="$(jq -r '.location_url // empty' /etc/simplevm/metadata.json 2>/dev/null)"
if [ -z "$location_url" ]; then
  echo "no location_url in /etc/simplevm/metadata.json; set SEEK_SUBPATH=/name_100 to override" >&2
  exit 1
fi
echo "/${location_url#/}"
