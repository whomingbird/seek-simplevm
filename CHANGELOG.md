# Changelog

## Unreleased

- Repository created from https://github.com/abecam/prepare-seek4science (Alain Becam).
- New layout: `compose/`, `scripts/`, `seed/`.
- SEEK image pinned to `fairdom/seek:1.18.6`.
- Sub-path is read from the SimpleVM metadata by `scripts/get_subpath.sh` and written to
  `compose/.env` before the first start.
- Unused exposed ports on db, solr and workers removed; credentials file removed from the repo.
