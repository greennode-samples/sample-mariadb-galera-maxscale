#!/usr/bin/env python3
"""Failover test client for Galera behind MaxScale.

Inserts a numbered row every ~50 ms through MaxScale (port 4006) for DURATION seconds and reports the
node that took the writes at the start, the longest gap without a successful write, and how many
acknowledged rows are missing at the end. ../test.sh stops that node during the run.
"""
import json, os, sys, time
import pymysql

DURATION = int(os.environ.get("DURATION", "50"))
PW = os.environ["APP_PASSWORD"]


def connect():
    return pymysql.connect(host="maxscale", port=4006, user="app", password=PW, database="sample",
                           autocommit=True, connect_timeout=2, read_timeout=3, write_timeout=3)


def writer_host(conn):
    cur = conn.cursor()
    cur.execute("START TRANSACTION")          # inside a transaction everything goes to the write node
    cur.execute("SELECT @@hostname")
    host = cur.fetchone()[0]
    cur.execute("COMMIT")
    return host


conn = None
for _ in range(30):
    try:
        conn = connect()
        break
    except Exception:
        time.sleep(1)
if conn is None:
    sys.exit("cannot connect to MaxScale")
conn.cursor().execute("CREATE TABLE IF NOT EXISTS t (id BIGINT PRIMARY KEY, v BIGINT) ENGINE=InnoDB")
before = writer_host(conn)
print(f"READY {before}", flush=True)

acked, last_ok, max_gap, errors = [], time.time(), 0.0, 0
start, i = time.time(), 0
while time.time() - start < DURATION:
    i += 1
    try:
        if conn is None:
            conn = connect()
        conn.cursor().execute("INSERT INTO t (id, v) VALUES (%s, %s)", (i, i))
        now = time.time()
        max_gap = max(max_gap, now - last_ok)
        last_ok = now
        acked.append(i)
    except Exception:
        errors += 1
        try:
            conn.close()
        except Exception:
            pass
        conn = None
    time.sleep(0.05)

time.sleep(2)
for _ in range(20):
    try:
        conn = connect()
        break
    except Exception:
        time.sleep(1)
cur = conn.cursor()
cur.execute("SELECT id FROM t")
present = {r[0] for r in cur.fetchall()}
after = writer_host(conn)
lost = sum(1 for n in acked if n not in present)
print(json.dumps({"writer_before": before, "writer_after": after, "writes_acked": len(acked),
                  "write_errors": errors, "longest_gap_s": round(max_gap, 2), "acked_writes_lost": lost}),
      flush=True)
