# Changelog

## Unreleased

- Repository created from https://github.com/abecam/prepare-seek4science (Alain Becam).
- New layout: `compose/`, `scripts/`, `seed/`.
- Compose file rebuilt from upstream SEEK v1.18.6 (`fairdom/seek:1.18.6`, MySQL 8.4, Solr 8.11.4,
  health checks, `docker/db.env`, Solr configset from the same tag). SimpleVM deviations kept:
  port 3838, `RAILS_RELATIVE_URL_ROOT` from `.env`, health check under the sub-path.
- Sub-path is read from the SimpleVM metadata by `scripts/get_subpath.sh` and written to
  `compose/.env` before the first start.
- Unused exposed ports on db, solr and workers removed; credentials file removed from the repo.
