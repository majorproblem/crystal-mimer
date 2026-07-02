# Mimer SQL Crystal Driver — Concurrent Load Test

A graphical web app that stress-tests the `crystal-mimer` driver's connection pooling and concurrency handling. It is **not** a claim that Mimer SQL is fast; it demonstrates driver-level concerns (pool checkout queuing, prepared-statement reuse, fiber vs. connection contention) that matter when evaluating a database driver.

## What it shows

| Parameter | What to explore |
|---|---|
| **Fiber count** | Crystal concurrent workers issuing queries |
| **Pool size** | `crystal-db` connection pool cap |
| Fibers > pool size | Fibers queue waiting for a free connection — watch QPS plateau and latency rise |
| **Prepared vs. literal** | Parameterized `?` statements vs. unique SQL strings — measures statement-cache benefit |
| **Workload** | Point SELECT (read-only) or mixed SELECT + UPDATE inside a transaction |

Live charts update every 200 ms showing throughput (q/s) and latency p50/p95/p99.

## Requirements

- Crystal ≥ 1.0 built with `-Dpreview_mt` (multi-threaded fibers)
- Mimer SQL C client library (`libmimerapi`) on `LD_LIBRARY_PATH` / `/usr/local/lib`
- A running Mimer SQL instance with a databank accessible to the configured ident

## Run locally

```sh
# 1. Install shards (from this directory)
shards install

# 2. Point at your Mimer instance
export MIMER_URL="mimer://SYSADM:yourpassword@/yourdatabase"

# 3. Build and run (multi-threaded)
crystal build src/main.cr --release -Dpreview_mt -o demo
./demo

# 4. Open http://localhost:3000
```

The app creates and populates a `demo_bench` table (10 000 rows) on startup. Existing runs reuse the table; restart to recreate it.

## Run with Docker Compose

> **Note:** The `Dockerfile` copies `libmimerapi.so` from `mimersql/mimersql_v11.0`. If the library lives at a different path in your Mimer image, adjust the `COPY --from=mimer-libs` lines in the `Dockerfile`. Similarly, confirm the correct image tag and `MIMER_SYSADM_PASSWORD` / databank name for your environment.

```sh
docker compose up --build
# Open http://localhost:3000
```

## Schema

```sql
CREATE TABLE demo_bench (
  id      INTEGER      NOT NULL PRIMARY KEY,
  val     NVARCHAR(100) NOT NULL,
  counter INTEGER       DEFAULT 0
)
```

10 000 rows are inserted in 20 batches of 500 (one transaction per batch).

## Architecture

```
Browser ←──── WebSocket (200 ms stats push) ─────┐
              HTTP GET /                           │
                                          Kemal (Crystal)
                                          ├── Runner  (N fibers)
                                          ├── Metrics (Atomic counters + latency ring)
                                          └── DB::Database (crystal-db pool, size = M)
                                                   │
                                          Mimer SQL (libmimerapi C API)
```

The app is compiled with `-Dpreview_mt` so Crystal fibers are multiplexed across OS threads, making pool contention real and observable.
