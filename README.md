# MariaDB Galera + MaxScale — GreenNode sample

A 3-node MariaDB Galera cluster (synchronous multi-master) behind MaxScale for read/write splitting and
automatic failover, plus a test that proves it. Runs on any machine with Docker, including a GreenNode vServer.

[![CI](https://github.com/GreenNode-Samples/sample-mariadb-galera-maxscale/actions/workflows/ci.yml/badge.svg)](https://github.com/GreenNode-Samples/sample-mariadb-galera-maxscale/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

## Quick start

```bash
git clone https://github.com/GreenNode-Samples/sample-mariadb-galera-maxscale && cd sample-mariadb-galera-maxscale
cp example.env .env              # then set ROOT_PASSWORD, APP_PASSWORD, MAXSCALE_PASSWORD (letters and digits)
docker compose up -d --build --wait
./test.sh                        # stops the write node during a write load, checks recovery
```

Expected output of `./test.sh`:

```
PASS  another node took over writes
PASS  writes resumed <= 30s
PASS  no acknowledged write lost
PASS  stopped node rejoined (size = 3)
```

## Connect your application

Point the application at MaxScale, never at one database node:

```
host: <docker host>   port: 4006   user: app   database: sample
```

Publish the port by uncommenting `ports: ["4006:4006"]` on the `maxscale` service. Inside the Compose network
the host is `maxscale`. Applications should reconnect on error: during a failover MaxScale drops connections to the failed node.

## Scale

Add a node: copy the `galera-3` block in `docker-compose.yml` as `galera-4` (own volume, own `hostname`),
make `maxscale` depend on it, and list it in `GALERA_NODES` in `.env`. Keep an odd number of nodes so a network split still has a majority.

## Versions and keeping up with changes

- Image versions are variables in `example.env` (`MARIADB_IMAGE`, `MAXSCALE_IMAGE`, `PYTHON_IMAGE`).
- CI runs the failover test on every push and **weekly**, so a change in an upstream image shows up as a red build.
- Nothing here depends on GreenNode-specific IDs, flavors, images or endpoints.

## Notes

- **First start vs restart:** `galera-1` bootstraps the cluster only when its data directory is empty. After that every node joins the running cluster.
- **Full outage** (all three nodes down): start the node with the most recent data first. Galera records this in `grastate.dat` (`safe_to_bootstrap: 1`); set that on the chosen node's volume and start it with `--wsrep-new-cluster`, then start the others.
- **State transfer** uses `rsync`, which blocks the donor node while a new node joins. For large datasets use `mariabackup`.
- Passwords are placed into SQL strings by `init/10-users.sh`; use letters and digits only.

## Running on GreenNode vServer

Install Docker on the VM and follow the quick start. For a multi-VM layout, open these ports between nodes in the
security group: `3306` (SQL), `4567` (Galera, TCP and UDP), `4568` (IST), `4444` (SST).

## Layout

| File | Purpose |
|---|---|
| `docker-compose.yml` | Topology: 3 Galera nodes, MaxScale, test client |
| `Dockerfile` | MariaDB image plus the Galera provider |
| `galera.cnf`, `galera-entrypoint.sh` | Galera settings and bootstrap logic |
| `maxscale-entrypoint.sh` | Generates the MaxScale config from `GALERA_NODES` |
| `init/10-users.sh` | App user and MaxScale user |
| `test.sh`, `tester/failover_test.py` | Failover test (PASS/FAIL) |
| `.github/workflows/ci.yml` | Runs the test on push and weekly |

## License

MIT — see [LICENSE](LICENSE).
