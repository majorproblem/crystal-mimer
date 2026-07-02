require "kemal"
require "json"
require "db"
require "crystal-mimer"

require "./metrics"
require "./runner"

METRICS = Metrics.new
RUNNER  = Runner.new

SOCKETS    = [] of HTTP::WebSocket
SOCKETS_MU = Mutex.new

class DbBox
  @mu = Mutex.new
  @db : DB::Database?

  def replace(uri : String) : DB::Database
    new_db = DB.open(uri)
    @mu.synchronize do
      @db.try(&.close)
      @db = new_db
    end
    new_db
  end

  def current : DB::Database?
    @mu.synchronize { @db }
  end
end

DB_BOX = DbBox.new

SCHEMA_READY = Atomic(Int32).new(0)
BASE_URI     = ENV["MIMER_URL"]? || "mimer://SYSADM:SYSADM@/testdb"

# Tracks pool_size for the stats push
POOL_SIZE = Atomic(Int32).new(5)

def build_uri(pool_size : Int32) : String
  "#{BASE_URI}?max_pool_size=#{pool_size}&initial_pool_size=1&max_idle_pool_size=#{pool_size}&checkout_timeout=30"
end

def setup_schema(db : DB::Database)
  begin
    db.exec "DROP TABLE demo_bench"
  rescue
  end
  db.exec "CREATE TABLE demo_bench (id INTEGER NOT NULL PRIMARY KEY, val NVARCHAR(100) NOT NULL, counter INTEGER DEFAULT 0)"
  20.times do |batch|
    db.transaction do |tx|
      cnn = tx.connection
      500.times do |j|
        id = batch * 500 + j + 1
        cnn.exec "INSERT INTO demo_bench VALUES (?, ?, 0)", id, "item-#{id}"
      end
    end
  end
end

def stats_json : String
  stats = METRICS.snapshot
  JSON.build do |j|
    j.object do
      j.field "qps", stats[:qps]
      j.field "p50", stats[:p50]
      j.field "p95", stats[:p95]
      j.field "p99", stats[:p99]
      j.field "errors", stats[:errors]
      j.field "elapsed", stats[:elapsed]
      j.field "active_fibers", RUNNER.active_fibers.get
      j.field "pool_size", POOL_SIZE.get
      j.field "state", RUNNER.running? ? "running" : "idle"
    end
  end
end

def broadcast(msg : String)
  SOCKETS_MU.synchronize do
    SOCKETS.each do |sock|
      sock.send(msg) rescue nil
    end
  end
end

# Stats push fiber — 200 ms interval
spawn do
  loop do
    sleep 200.milliseconds
    broadcast(stats_json)
  end
end

# Initialize schema on startup using a single connection
spawn do
  db = DB_BOX.replace(build_uri(1))
  broadcast(%({"event":"schema_setup","state":"started"}))
  setup_schema(db)
  SCHEMA_READY.set(1)
  broadcast(%({"event":"schema_setup","state":"done"}))
rescue ex
  broadcast(%({"event":"error","message":#{ex.message.to_json}}))
end

# ── HTTP routes ───────────────────────────────────────────────────────────────

get "/" do |env|
  env.response.content_type = "text/html"
  File.read(File.join(__DIR__, "..", "public", "index.html"))
end

# ── WebSocket ─────────────────────────────────────────────────────────────────

ws "/ws" do |socket|
  SOCKETS_MU.synchronize { SOCKETS << socket }

  # Immediately sync schema state so late-connecting clients don't get stuck
  if SCHEMA_READY.get == 1
    socket.send(%({"event":"schema_setup","state":"done"}))
  else
    socket.send(%({"event":"schema_setup","state":"started"}))
  end

  socket.on_message do |msg|
    begin
      cmd = JSON.parse(msg)
      case cmd["action"].as_s
      when "start"
        fibers    = cmd["fibers"].as_i
        pool_size = cmd["pool_size"].as_i
        workload  = cmd["workload"].as_s
        prepared  = cmd["prepared"].as_bool

        RUNNER.stop
        METRICS.stop!
        POOL_SIZE.set(pool_size)
        db = DB_BOX.replace(build_uri(pool_size))
        RUNNER.start(db, fibers, workload, prepared, METRICS)
      when "stop"
        RUNNER.stop
        METRICS.stop!
      end
    rescue
      # ignore malformed messages
    end
  end

  socket.on_close do
    SOCKETS_MU.synchronize { SOCKETS.delete(socket) }
  end
end

Kemal.config.port = (ENV["PORT"]? || "3000").to_i
Kemal.run
