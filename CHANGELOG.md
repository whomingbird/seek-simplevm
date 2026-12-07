# Changelog

## Unreleased

### Setup script hardening
- `setup.sh` is re-runnable: volumes, seed, import, admin password and boot service are skipped
  when already done; a failed run can be repeated.
- Progress output while waiting, timeout (`READY_TIMEOUT`, default 1500 s) with the container
  log on failure; readiness checked via `/<sub-path>/up`.
- Installs jq and Docker when missing.
- Database passwords generated into `compose/docker/db.env` (not committed); random admin
  password set after the seed, printed once and stored in `compose/.state/admin_password`.
- Puma workers fixed to 2 (`PUMA_WORKERS_NUM` in `.env`).
- Sub-path applied at every boot by `systemd/seek-simplevm.service` → `scripts/boot.sh`;
  cached pages are cleared when it changed (snapshot support). The boot script waits for a
  successful metadata fetch (up to `METADATA_WAIT`, default 600 s) because a VM from a snapshot
  still carries the old `metadata.json` at boot.
- FAIRDOMHub import optional (`IMPORT_INVESTIGATION`), its failure does not abort the setup.

- Repository created from https://github.com/abecam/prepare-seek4science (Alain Becam).
- New layout: `compose/`, `scripts/`, `seed/`.
- Compose file rebuilt from upstream SEEK v1.18.6 (`fairdom/seek:1.18.6`, MySQL 8.4, Solr 8.11.4,
  health checks, `docker/db.env`, Solr configset from the same tag). SimpleVM deviations kept:
  port 3838, `RAILS_RELATIVE_URL_ROOT` from `.env`, health check under the sub-path.
- Sub-path is read from the SimpleVM metadata by `scripts/get_subpath.sh` and written to
  `compose/.env` before the first start.
- Unused exposed ports on db, solr and workers removed; credentials file removed from the repo.
