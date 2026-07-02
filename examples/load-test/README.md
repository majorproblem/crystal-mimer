# Mimer SQL Crystal Driver — Concurrent Load Test

A graphical web app for exploring the `crystal-mimer` driver's connection pooling, prepared-statement handling, and concurrency behaviour in real time. Run it against a live Mimer SQL instance, adjust fibers and pool size from the browser, and watch throughput and latency charts update live over WebSocket.

## About Mimer SQL

Mimer SQL is a fully ACID-compliant relational database with one of the strongest records of SQL standard conformance of any commercial RDBMS. It is developed by Mimer Information Technology (Uppsala, Sweden) and is available for Linux, Windows, macOS, OpenVMS, and several embedded targets.

Connections go through a session-based C API (`libmimerapi`). Each session is independent — there is no shared global state between concurrent sessions — which makes the driver straightforwardly thread-safe at the connection level. Mimer manages transactions implicitly: every session is always inside a transaction. A read-only `SELECT` that is never wrapped in an explicit `BEGIN`/`COMMIT` still runs under an implicit read transaction, which the driver commits when the connection is returned to the pool (see `after_release` in `../../src/mimer/connection.cr`).

Prepared statements are first-class in the C API. `MimerBeginStatement8` compiles the SQL and returns a statement handle; `MimerExecute` / `MimerOpenCursor` then run it without re-parsing. The handle must be released with `MimerEndStatement` after each use (the driver does this automatically) and re-prepared on the next call — an important detail that lets DDL run freely between queries on the same table.

## What the demo exercises

| Control | What to watch |
|---|---|
| **Fiber count** | Crystal concurrent workers, each issuing queries in a tight loop |
| **Pool size** | Maximum simultaneous connections to Mimer (`max_pool_size` on the URI) |
| Fibers > pool size | Fibers queue on pool checkout — QPS plateaus, latency rises as the queue fills |
| Fibers ≤ pool size | Connections are always available — latency stays flat |
| **Prepared statements ON** | The same `?`-parameterised handle is reused across calls on each connection |
| **Prepared statements OFF** | A unique SQL string is built per query (e.g. `WHERE id = 4217`) — every call re-prepares, bypassing the statement cache |
| **Point SELECT** | Read-only: `SELECT val FROM demo_bench WHERE id = ?` — no contention between fibers |
| **Mixed SELECT + UPDATE** | Each iteration opens a transaction, reads a row, increments its counter, and commits — exercises write concurrency |

## Building

Requirements:

- Crystal ≥ 1.0
- Mimer SQL C client library (`libmimerapi`) in `/usr/local/lib` (installed with the Mimer SQL client or server package)

```sh
# From this directory
shards install
crystal build src/main.cr --release -Dpreview_mt -o demo
```

The `-Dpreview_mt` flag enables Crystal's multi-threaded scheduler. Without it, all fibers run cooperatively on a single OS thread and the blocking C API calls starve the stats-push fiber, making the UI appear frozen.

## Running

```sh
# Point at your Mimer instance (defaults to mimer://SYSADM:SYSADM@/testdb)
export MIMER_URL="mimer://USER:PASSWORD@/DATABASE"

./demo
```

Open **http://localhost:3000** in a browser.

To use a non-default port:

```sh
PORT=8080 ./demo
```

### First launch

On startup the demo creates and populates the `demo_bench` table (10 000 rows, 20 transactions of 500 inserts each). A loading overlay shows while this runs — typically a few seconds. The table persists across runs; restart the server to recreate it from scratch.

### Running a test

1. Choose a **workload** from the dropdown: *Point SELECT* or *Mixed SELECT + UPDATE*.
2. Toggle **Use prepared statements** on or off to compare statement-cache behaviour.
3. Set **Fibers** — how many concurrent Crystal workers to spawn.
4. Set **Pool size** — how many simultaneous Mimer connections to allow.
5. Click **Start**. The charts begin updating immediately.
6. Click **Stop** to end the run. The final throughput figure is held on screen.

To start a fresh run with different settings, adjust the controls and click **Start** again — the previous run stops automatically.

### Suggested experiments

**Pool contention:** Set Fibers to 20 and Pool size to 3. Watch latency climb as 17 fibers sit waiting for a connection, and QPS tops out at what 3 connections can sustain.

**Prepared vs. unprepared:** Set Fibers and Pool size to the same value (e.g. both 8) so pool contention is zero. Toggle *Use prepared statements* between runs. The unprepared run re-issues `MimerBeginStatement8` on every query; the throughput gap measures the cost of SQL compilation.

**Write contention:** Switch to *Mixed SELECT + UPDATE*. Mimer SQL uses optimistic concurrency control — there are no locks, so readers and writers never block each other. Instead, when two fibers update the same row at the same time, one transaction will be rolled back with a serialization conflict. With 10 000 rows and many fibers the collision rate stays low; crank the fiber count up and watch the error counter climb as conflicts become more frequent.

## UI reference

### Stat bar

| Metric | Meaning |
|---|---|
| **Throughput (q/s)** | Queries completed per second, averaged over the full run duration |
| **p50 latency** | Median query round-trip time — half of queries in the last interval were faster than this |
| **p95 latency** | 95th-percentile latency — 1 in 20 queries took longer than this |
| **p99 latency** | 99th-percentile latency — 1 in 100 queries took longer than this |
| **Active fibers** | Worker fibers currently executing; counts down to zero after Stop |
| **Errors** | Queries that raised an exception (pool timeout, connection error, etc.) |

Latency percentiles are computed from queries that completed in the **most recent 200 ms window** and reset each interval, so they reflect current behaviour rather than a run-long average. QPS is cumulative from the moment Start was clicked.

### Charts

**Throughput** — QPS over time. A flat line indicates the bottleneck is the connection pool (pool size too small for the fiber count) or Mimer itself. A rising line indicates the pool is still warming up.

**Latency percentiles** — p50 (green), p95 (orange), p99 (red) over time. A widening gap between p50 and p99 indicates tail latency: most queries are fast but a few are waiting for something (a lock, a pool slot, or an OS scheduler delay).

## Schema

```sql
CREATE TABLE demo_bench (
  id      INTEGER       NOT NULL PRIMARY KEY,
  val     NVARCHAR(100) NOT NULL,
  counter INTEGER       DEFAULT 0
)
```

## Where to find the driver constructs in the code

| Concept | File | What to look at |
|---|---|---|
| Prepared statement reuse | `src/runner.cr` | `run_point_select` — the `prepared` branch uses `?` params; the literal branch builds a unique SQL string each call |
| Explicit transactions | `src/runner.cr` | `run_mixed_rw` — `db.transaction` maps to `MimerBeginTransaction` / `MimerEndTransaction` in the driver |
| Connection pool config | `src/main.cr` | `build_uri` — `max_pool_size`, `initial_pool_size`, `checkout_timeout` are URI query parameters consumed by `crystal-db` |
| Pool checkout queuing | `src/runner.cr` | When fibers > pool size, `db.query_one` waits inside `crystal-db`'s pool until a connection is free |
| Latency measurement | `src/metrics.cr` | `record` captures `Time.instant` before and after each `query_one` / `transaction` call |
| C API session lifecycle | `../../src/mimer/connection.cr` | `MimerBeginSession8` on connect, `MimerEndSession` on close, `MimerEndTransaction COMMIT` in `after_release` |
| Implicit read transaction | `../../src/mimer/connection.cr` | `after_release` — commits the implicit transaction so returned connections are clean for the next caller |
| Statement handle lifecycle | `../../src/mimer/statement.cr` | `release_mimer_stmt` + `ensure_prepared` — handle is freed after each use and re-created lazily |

## Architecture

```
Browser ←─── WebSocket (200 ms stats push) ────┐
             HTTP GET /                          │
                                        Kemal (Crystal, -Dpreview_mt)
                                        ├── Runner   — N worker fibers
                                        ├── Metrics  — Atomic counters + per-interval latency samples
                                        └── DB::Database (crystal-db pool, M connections)
                                                 │
                                        libmimerapi.dylib / .so
                                                 │
                                        Mimer SQL server
```

## Docker Compose

> The `Dockerfile` copies `libmimerapi.so` from `mimersql/mimersql_v11.0`. Adjust the `COPY --from=mimer-libs` paths and image tag to match your Mimer installation if the library is installed elsewhere.

```sh
docker compose up --build
# Open http://localhost:3000
```
