#!/bin/sh
# Starts MariaDB as a Galera node.
# GALERA_NODES: comma-separated peers (default galera-1,galera-2,galera-3).
# BOOTSTRAP=1 (galera-1): form a new cluster, but ONLY on the very first start (empty data dir).
# After that the node restarts and joins the running cluster like any other node.
set -e
ARGS="--wsrep-cluster-address=gcomm://${GALERA_NODES} --wsrep-node-address=$(hostname -i | awk '{print $1}') --wsrep-node-name=$(hostname)"
if [ "${BOOTSTRAP:-0}" = "1" ] && [ ! -d /var/lib/mysql/mysql ]; then
  ARGS="$ARGS --wsrep-new-cluster"
fi
# FORCE_BOOTSTRAP=1 (galera-1 only): recover after a full outage. Marks this node's data as safe to bootstrap.
if [ "${FORCE_BOOTSTRAP:-0}" = "1" ] && [ -f /var/lib/mysql/grastate.dat ]; then
  sed 's/^safe_to_bootstrap:.*/safe_to_bootstrap: 1/' /var/lib/mysql/grastate.dat > /tmp/grastate.dat
  cat /tmp/grastate.dat > /var/lib/mysql/grastate.dat   # keep owner and mode of the original file
  ARGS="$ARGS --wsrep-new-cluster"
fi
# shellcheck disable=SC2086
exec docker-entrypoint.sh mariadbd $ARGS
