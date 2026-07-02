class Metrics
  @mu = Mutex.new
  @latencies = [] of Float64
  @completed = Atomic(Int64).new(0)
  @errors = Atomic(Int64).new(0)
  @start_time : Time::Instant? = nil
  @stop_time : Time::Instant? = nil

  def start!
    @completed.set(0)
    @errors.set(0)
    @start_time = Time.instant
    @stop_time = nil
    @mu.synchronize { @latencies.clear }
  end

  def stop!
    @stop_time = Time.instant
  end

  def record(ms : Float64)
    @completed.add(1)
    @mu.synchronize { @latencies << ms }
  end

  def record_error
    @errors.add(1)
  end

  def snapshot : {qps: Float64, p50: Float64, p95: Float64, p99: Float64, errors: Int64, elapsed: Float64}
    lats = @mu.synchronize do
      copy = @latencies.dup
      @latencies.clear
      copy
    end
    lats.sort!

    now = @stop_time || Time.instant
    elapsed = (t = @start_time) ? (now - t).total_seconds : 0.0
    qps = elapsed > 0 ? @completed.get.to_f / elapsed : 0.0

    {
      qps:     qps.round(1),
      p50:     percentile(lats, 50).round(2),
      p95:     percentile(lats, 95).round(2),
      p99:     percentile(lats, 99).round(2),
      errors:  @errors.get,
      elapsed: elapsed.round(1),
    }
  end

  private def percentile(sorted : Array(Float64), pct : Int32) : Float64
    return 0.0 if sorted.empty?
    idx = ((sorted.size - 1) * pct / 100.0).round.to_i
    sorted[idx]
  end
end
