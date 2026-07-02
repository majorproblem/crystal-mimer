require "db"

class Runner
  # 0 = idle, 1 = running
  @state = Atomic(Int32).new(0)
  @active_fibers = Atomic(Int32).new(0)

  getter active_fibers

  def running? : Bool
    @state.get == 1
  end

  def start(db : DB::Database, fiber_count : Int32, workload : String, prepared : Bool, metrics : Metrics)
    @state.set(1)
    metrics.start!

    fiber_count.times do
      @active_fibers.add(1)
      spawn do
        rng = Random.new
        begin
          while @state.get == 1
            t0 = Time.instant
            begin
              case workload
              when "point_select" then run_point_select(db, rng, prepared)
              when "mixed_rw"     then run_mixed_rw(db, rng, prepared)
              end
              metrics.record((Time.instant - t0).total_milliseconds)
            rescue ex : Exception
              metrics.record_error
            end
          end
        ensure
          @active_fibers.sub(1)
        end
      end
    end
  end

  def stop
    @state.set(0)
  end

  private def run_point_select(db : DB::Database, rng : Random, prepared : Bool)
    id = rng.rand(1..10_000)
    if prepared
      db.query_one "SELECT val FROM demo_bench WHERE id = ?", id, as: String
    else
      db.query_one "SELECT val FROM demo_bench WHERE id = #{id}", as: String
    end
  end

  private def run_mixed_rw(db : DB::Database, rng : Random, prepared : Bool)
    id = rng.rand(1..10_000)
    db.transaction do |tx|
      cnn = tx.connection
      if prepared
        cnn.query_one "SELECT val FROM demo_bench WHERE id = ?", id, as: String
        cnn.exec "UPDATE demo_bench SET counter = counter + 1 WHERE id = ?", id
      else
        cnn.query_one "SELECT val FROM demo_bench WHERE id = #{id}", as: String
        cnn.exec "UPDATE demo_bench SET counter = counter + 1 WHERE id = #{id}"
      end
    end
  end
end
