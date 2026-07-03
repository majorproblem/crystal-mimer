# Mimer SQL — Server Performance Dashboard

A graphical web dashboard that polls `miminfo --performance` on a configurable timer and displays live buffer, transaction, and I/O statistics for a running Mimer SQL server.

> **Unix/macOS only.** The dashboard reads `/etc/sqlhosts` to discover databases and shells out to `miminfo`. Both are part of the standard Mimer SQL installation on UNIX-like operating systems; this example does not run on Windows.

## What it shows

| Metric | Where it comes from |
|---|---|
| **Server status** | `System status is up/down` in `miminfo --performance` |
| **Server uptime** | Computed from `System started at` in the output |
| **Request / background / I/O threads** | Thread count fields |
| **Open tables** | `No. of tables currently open` vs. `Max number of tables open concurrently` |
| **Open databanks** | `No. of databanks currently open` vs. max |
| **Pages written** | `No. of pages written to disk` (cumulative since server start) |
| **Errors** | `Error count` (cumulative since server start) |
| **Buffer cache fault rate (%)** | `No. of page faults` / `No. of page requests` per buffer pool size (4 K, 32 K, 128 K), as reported by `miminfo` — cumulative from server start |
| **Transaction throughput** | Commits/s and aborts/s computed as the delta between successive polls |

### Buffer fault rate

Mimer SQL maintains three separate buffer pools for different page sizes. A *page fault* occurs when a requested page is not in the buffer and must be read from disk. The fault rate shown is the cumulative percentage since the server was last started. A well-warmed server typically shows a rate below 5 % for heavily accessed pages; a freshly started server may spike until the buffer fills.

### Transaction throughput

Because `miminfo --performance` reports cumulative counters, the chart computes the rate from the difference between consecutive readings divided by the elapsed time. The first poll after selecting a database or starting the server produces no rate data point; subsequent polls will show the actual throughput.

## Building

Requirements:

- Crystal ≥ 1.0
- `miminfo` in `PATH` (part of the Mimer SQL client or server package)
- `/etc/sqlhosts` with at least one LOCAL or REMOTE database entry

```sh
# From this directory
shards install
crystal build src/main.cr --release -o miminfo-perf
```

No `-Dpreview_mt` is needed — this app runs a subprocess and serves HTTP, with no blocking C API calls competing for OS threads.

## Running

```sh
./miminfo-perf
```

Open **http://localhost:3000** in a browser.

To use a non-default port:

```sh
PORT=8080 ./miminfo-perf
```

### Selecting a database

The **Database** dropdown is populated from the LOCAL and REMOTE sections of `/etc/sqlhosts`. Choosing a different database passes that name as the argument to `miminfo --performance <database>`, directing the query at whichever Mimer SQL server hosts that database. For remote databases, `miminfo` connects over TCP to the configured node.

### Refresh interval

Choose from *Manual*, *5 s*, *10 s* (default), *30 s*, or *60 s*. Use **↻ Refresh now** to force an immediate reading regardless of the timer setting. When you change the selected database, the charts reset and an immediate poll fires.

A 1-second server-side cache prevents multiple browser tabs from each invoking `miminfo` independently; the underlying command runs at most once per second per database.

## UI reference

### Stat bar

| Card | Meaning |
|---|---|
| **Status** | `up` or `down` as reported by the Mimer server; green or red |
| **Request threads** | Number of active request-handler threads; background and I/O thread counts appear below |
| **Open tables** | How many table descriptors the server currently holds, out of the configured maximum |
| **Open databanks** | How many databank files are open, out of the configured maximum |
| **Pages written** | Total pages flushed to disk since last server start — reflects write activity |
| **Errors** | Server error count since last start; should be zero on a healthy server |

### Charts

**Buffer cache fault rate** — one line per buffer pool size (4 K green, 32 K orange, 128 K red). Each data point is the cumulative fault percentage from `miminfo`. A flat line means the cache is stable; a rising line indicates new data is being loaded. Values near zero indicate the working set fits comfortably in the buffer pool.

**Transaction throughput** — commits/s (blue) and aborts/s (red) computed from consecutive poll deltas. Aborts in Mimer SQL are serialization failures from its optimistic concurrency control, not lock timeouts. A persistent spread between commits and aborts indicates write contention on hot rows.

## Where to find the code constructs

| Concept | File | What to look at |
|---|---|---|
| Subprocess invocation | `src/miminfo.cr` | `Miminfo.run` — uses `Process.run` to call `miminfo` and captures stdout |
| Output parser | `src/miminfo.cr` | `Miminfo.parse` — a single-pass `case/when` regex scan over the output lines; state machine tracks the current buffer-pool section |
| `/etc/sqlhosts` parsing | `src/sqlhosts.cr` | `SqlHosts.databases` — section-aware line scanner that extracts database names from LOCAL and REMOTE blocks |
| Response caching | `src/main.cr` | `cached_stats` — 1-second per-database cache backed by a `Mutex`-protected `Hash` |
| Client-side polling | `public/index.html` | `startTimer` / `poll` — `setInterval` drives `fetch` calls to `/api/stats`; delta rates computed in JS between successive responses |
| Chart rendering | `public/index.html` | `pushPoint` — appends one data point per poll to both Chart.js series and evicts old points to keep the rolling window at `MAX_POINTS` |

## Architecture

```
Browser ←── HTTP polling (configurable interval) ──┐
             GET /api/stats?db=<name>               │
             GET /api/databases                     │
                                           Kemal (Crystal)
                                           ├── GET /api/databases → SqlHosts.databases
                                           └── GET /api/stats     → Miminfo.run(db)
                                                        │
                                               Process.run("miminfo", ["--performance", db])
                                                        │
                                               Mimer SQL server (local or remote)
```

No database connection is opened by this app; it talks to the Mimer server exclusively through the `miminfo` command-line tool.
