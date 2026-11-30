#!/bin/sh
# Generates /etc/maxscale.cnf from GALERA_NODES and MAXSCALE_PASSWORD, then starts MaxScale.
# Listener :4006 = read/write split. Writes go to one Galera node; MaxScale moves to another when it fails.
set -e
CNF=/etc/maxscale.cnf
SERVERS=""
{
  echo "[maxscale]"
  echo "threads=auto"
  for n in $(echo "$GALERA_NODES" | tr ',' ' '); do
    echo "[$n]"
    echo "type=server"
    echo "address=$n"
    echo "port=3306"
    SERVERS="${SERVERS:+$SERVERS,}$n"
  done
  echo "[Galera-Monitor]"
  echo "type=monitor"
  echo "module=galeramon"
  echo "servers=$SERVERS"
  echo "user=maxscale"
  echo "password=$MAXSCALE_PASSWORD"
  echo "monitor_interval=1000ms"
  echo "[RW-Service]"
  echo "type=service"
  echo "router=readwritesplit"
  echo "servers=$SERVERS"
  echo "user=maxscale"
  echo "password=$MAXSCALE_PASSWORD"
  echo "[RW-Listener]"
  echo "type=listener"
  echo "service=RW-Service"
  echo "protocol=MariaDBClient"
  echo "port=4006"
} > "$CNF"
chmod 644 "$CNF"
exec maxscale -d -U maxscale -l stdout
