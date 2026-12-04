# SEEK in SimpleVM

Run [FAIRDOM-SEEK](https://seek4science.org/) on a [de.NBI SimpleVM](https://simplevm.denbi.de/)
"webservice" VM with one script. The instance gets a public URL from SimpleVM, the example data
set, two accounts and, optionally, a FAIRDOMHub investigation copied in.

This repository continues the work of Alain Becam in
[abecam/prepare-seek4science](https://github.com/abecam/prepare-seek4science).
Maintainer: Xiaoming Hu (HITS). Goal: a one-click SEEK research environment in SimpleVM.

SEEK version: **1.18.6** (`fairdom/seek:1.18.6`).

## Layout

| Path | Purpose |
|------|---------|
| `compose/docker-compose.yml` | Upstream SEEK v1.18.6 compose (MySQL 8.4, Solr 8.11.4, health checks) with the SimpleVM deviations: port 3838, sub-path from `${SEEK_SUBPATH}` |
| `compose/docker/db.env.example` | Database settings; `setup.sh` copies it to `db.env` with generated passwords |
| `compose/solr/seek/conf/` | Solr configset, copied from SEEK v1.18.6 (`solr/seek/conf`) |
| `compose/.env.example` | Example of the `.env` the setup script writes |
| `scripts/setup.sh` | Setup on a fresh VM; safe to run again, every step skips itself when already done |
| `scripts/get_subpath.sh` | Reads the sub-path from `/etc/simplevm/metadata.json` |
| `scripts/apply_subpath.sh` | Writes the sub-path into `compose/.env` |
| `scripts/boot.sh` | Run at every boot: re-applies the sub-path, clears cached pages if it changed, starts the stack |
| `systemd/seek-simplevm.service` | Boot service installed by `setup.sh` |
| `compose/.state/` | Generated admin password and markers, on the VM only |
| `seed/import_investigation.py` | Copies a FAIRDOMHub investigation into the new instance via the JSON API |
| `seed/config.example.json` | Settings for the import script (copy to `seed/config.json` to change them) |

## Quick start

### 1. Create the webservice VM

In the SimpleVM portal: *Virtual machines → Create webservice*. Flavour with at least
4 vCPU / 8 GB RAM, image *webservice*, your SSH key. Wait until the VM is active; the
*Research environment* tab shows the URL with the sub-path SimpleVM assigned, e.g.
`https://simplevm-proxy-prod.denbi.dkfz.de/<name>_100`. The script reads it from the VM metadata,
you do not need to copy it.

### 2. Run the setup on the VM

```bash
git clone https://github.com/whomingbird/seek-simplevm.git
seek-simplevm/scripts/setup.sh
```

The script installs jq and Docker if missing, reads the sub-path, writes `compose/.env`,
generates the database passwords, creates the Docker volumes, starts the stack, waits until SEEK
answers (progress every minute, gives up after 25 minutes), seeds the example data, imports
FAIRDOMHub investigation 658, sets a random admin password and installs a boot service.
Expect 10–20 minutes depending on the flavour. At the end it prints the URL and the admin
password.

The script can be run again at any time: steps that were already done are skipped, so a run
that failed half-way can simply be repeated.

Container names: `seek`, `seek-workers`, `seek-mysql`, `seek-solr`.

Options: `SEEK_SUBPATH=/name_100 scripts/setup.sh` overrides the metadata;
`IMPORT_INVESTIGATION= scripts/setup.sh` skips the import; `READY_TIMEOUT=3000` waits longer.

### 3. Open SEEK

Use the URL from the *Research environment* tab **with a trailing slash**:
`https://simplevm-proxy-prod.denbi.dkfz.de/<name>_100/`.

- *Authorization* **Active**: private, only you and invited users can open it, after a
  LifeScience or Google login at the SimpleVM proxy.
- *Authorization* **Inactive**: public for everyone with the link. Click the shield button to
  switch.

### 4. Log in

| Login | Password | Role |
|-------|----------|------|
| admin | printed at the end of `setup.sh`, also in `compose/.state/admin_password` on the VM | administrator |
| guest | guestguest | normal user |

Note the admin password before you make the instance public. Optionally set
*Admin → Site configuration → site base host* to `https://simplevm-proxy-prod.denbi.dkfz.de`.

The LifeScience login at the proxy does not log you into SEEK. SEEK accounts are local:
register on the SEEK page or let the admin create accounts.

## Operating

```bash
cd seek-simplevm/compose
docker compose stop        # keep data
docker compose up -d       # restart (assets are recompiled, a few minutes)
docker compose down -v     # remove containers and volumes = all data
```

Data lives in the Docker volumes `seek-filestore`, `seek-mysql-db`, `seek-solr-data` and
`seek-cache` and survives a VM restart. After a reboot the boot service starts the stack again;
`systemctl status seek-simplevm` shows what it did.

A VM started from a **snapshot** of a set-up VM gets a new sub-path from SimpleVM. The boot
service picks it up, clears the cached pages and starts SEEK under the new path; the data and
the admin password from the snapshot are kept.

## Troubleshooting

| Symptom | Cause / fix |
|---------|-------------|
| Proxy shows "50x: An error occurred…" | SEEK not ready yet (wait for `Listening on` in `docker logs seek`), or the proxy backend is stale: recreate the connection configuration on the *Research environment* tab. On the VM `curl -s -o /dev/null -w '%{http_code}\n' http://localhost:3838/<sub-path>/` should print 200. |
| URL without sub-path gives 403 | Expected. Use the URL with sub-path and trailing slash. |
| Links on the home page lose the sub-path | Pages were cached before the sub-path was set: `docker compose exec seek bundle exec rails runner 'Rails.cache.clear'` |
| Script stops with "no location_url" | `sudo bash /etc/simplevm/utils/get_metadata.sh; cat /etc/simplevm/metadata.json`. If the field is missing, ask the SimpleVM helpdesk, or pass `SEEK_SUBPATH=/<name>_100`. |
| No proxy requests reach SEEK | `docker exec seek tail /tmp/access.log`; only 172.x addresses means the request never reaches the VM: SimpleVM side (connection configuration, Ports tab). |

## Known limitations

- No email on the VM: registration confirmation and notifications do not work.
- Assets are recompiled at every container start because of the sub-path.
- The FAIRDOMHub import needs network access to fairdomhub.org and runs only on the first setup.
- SEEK 1.19 (Redis, Solid Queue, Solr config in the image) follows once the release image exists.

## License

MIT, see `LICENSE`.
