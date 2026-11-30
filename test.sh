#!/usr/bin/env bash
# Failover test: stop the Galera node that is taking writes while a client inserts through MaxScale.
# PASS = another node took over within MAX_GAP seconds, no acknowledged write was lost, and the
# stopped node rejoined the cluster (cluster size back to 3).
set -euo pipefail
cd "$(dirname "$0")"
MAX_GAP="${MAX_GAP:-30}"
DC="docker compose"
[ -f .env ] || { echo "Missing .env - run: cp example.env .env  and set the passwords"; exit 1; }
# shellcheck disable=SC1091
set -a; . ./.env; set +a

cluster_size() {
  $DC exec -T galera-2 mariadb -uroot -p"$ROOT_PASSWORD" -N -e "SHOW STATUS LIKE 'wsrep_cluster_size'" 2>/dev/null | awk '{print $2}'
}

# No --build here: rebuilding the image recreates all three DB nodes at once (a full cluster restart,
# which Galera cannot bootstrap by itself). Run "docker compose up -d --build --wait" once beforehand.
$DC up -d --wait >/dev/null
for _ in $(seq 1 30); do [ "$(cluster_size)" = "3" ] && break; sleep 2; done
echo "==> cluster size: $(cluster_size)"

OUT="$(mktemp)"
echo "==> Starting write client (50 s)"
$DC --profile test run --rm -T tester > "$OUT" &
CLIENT=$!
until grep -q '^READY' "$OUT" 2>/dev/null; do sleep 1; done
WRITER="$(grep '^READY' "$OUT" | awk '{print $2}')"
sleep 8
echo "==> Stopping the write node: $WRITER"
$DC stop "$WRITER" >/dev/null
wait "$CLIENT"
RESULT="$(tail -n 1 "$OUT")"
echo "$RESULT"

echo "==> Restarting $WRITER (should rejoin)"
$DC start "$WRITER" >/dev/null
SIZE=""
for _ in $(seq 1 45); do
  SIZE="$(cluster_size || true)"; [ "$SIZE" = "3" ] && break; sleep 4
done
echo "cluster size after rejoin: ${SIZE:-unknown}"

python3 - "$RESULT" "$MAX_GAP" "${SIZE:-0}" <<'PY'
import json, sys
r, max_gap, size = json.loads(sys.argv[1]), float(sys.argv[2]), sys.argv[3]
checks = {
  "another node took over writes":      r["writer_before"] != r["writer_after"],
  f"writes resumed <= {max_gap:.0f}s":   r["longest_gap_s"] <= max_gap,
  "no acknowledged write lost":         r["acked_writes_lost"] == 0,
  "stopped node rejoined (size = 3)":   size == "3",
}
for k, v in checks.items():
    print(("PASS  " if v else "FAIL  ") + k)
sys.exit(0 if all(checks.values()) else 1)
PY
