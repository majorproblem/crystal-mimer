module Miminfo
  class BufferPool
    include JSON::Serializable

    property size : String = ""
    property page_buffers : Int64 = 0_i64
    property page_requests : Int64 = 0_i64
    property page_faults : Int64 = 0_i64
    property fault_pct : Float64 = 0.0
    property swapped_out : Int64 = 0_i64

    def initialize
    end
  end

  class Stats
    include JSON::Serializable

    property timestamp : String = ""
    property database : String = ""
    property system_started : String = ""
    property status : String = ""
    property error_count : Int64 = 0_i64
    property request_threads : Int64 = 0_i64
    property background_threads : Int64 = 0_i64
    property io_threads : Int64 = 0_i64
    property pages_allocated : Int64 = 0_i64
    property pages_freed : Int64 = 0_i64
    property pages_written : Int64 = 0_i64
    property buffers : Array(BufferPool) = [] of BufferPool
    property tx_commits : Int64 = 0_i64
    property tx_read_commits : Int64 = 0_i64
    property tx_checks : Int64 = 0_i64
    property tx_aborts : Int64 = 0_i64
    property databanks_open : Int64 = 0_i64
    property databanks_max : Int64 = 0_i64
    property tables_open : Int64 = 0_i64
    property tables_max : Int64 = 0_i64

    def initialize
    end
  end

  def self.run(database : String) : Stats
    output = IO::Memory.new
    Process.run("miminfo", args: ["--performance", database],
                output: output, error: output)
    parse(output.to_s, database)
  end

  def self.parse(text : String, database : String) : Stats
    stats = Stats.new
    stats.database = database
    current : BufferPool? = nil

    text.each_line do |line|
      case line
      when /\*\*\*\s+Mimer SQL runtime statistics\s+(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})/
        stats.timestamp = $1
      when /System started at\s+(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})/
        stats.system_started = $1
      when /System status is\s+(\w+)/
        stats.status = $1
      when /Error count\s*:\s*(\d+)/
        stats.error_count = $1.to_i64
      when /No\. of request threads\s*:\s*(\d+)/
        stats.request_threads = $1.to_i64
      when /No\. of background threads\s*:\s*(\d+)/
        stats.background_threads = $1.to_i64
      when /No\. of I\/O threads\s*:\s*(\d+)/
        stats.io_threads = $1.to_i64
      when /No\. of pages allocated\s*:\s*(\d+)/
        stats.pages_allocated = $1.to_i64
      when /No\. of pages freed\s*:\s*(\d+)/
        stats.pages_freed = $1.to_i64
      when /No\. of pages written to disk\s*:\s*(\d+)/
        stats.pages_written = $1.to_i64
      when /Buffer size (\d+K)/
        current.try { |b| stats.buffers << b }
        current = BufferPool.new
        current.size = $1
      when /No\. of page buffers\s*:\s*(\d+)/
        current.try { |b| b.page_buffers = $1.to_i64 }
      when /No\. of page requests\s*:\s*(\d+)/
        current.try { |b| b.page_requests = $1.to_i64 }
      when /No\. of page faults\s*:\s*(\d+)\s+(\d+)\s*%/
        current.try do |b|
          b.page_faults = $1.to_i64
          b.fault_pct   = $2.to_f64
        end
      when /No\. of page faults\s*:\s*(\d+)/
        current.try { |b| b.page_faults = $1.to_i64 }
      when /No\. of pages swapped out\s*:\s*(\d+)/
        current.try { |b| b.swapped_out = $1.to_i64 }
      when /No\. of transaction commits\s*:\s*(\d+)/
        current.try { |b| stats.buffers << b }
        current = nil
        stats.tx_commits = $1.to_i64
      when /No\. of read commits\s*:\s*(\d+)/
        stats.tx_read_commits = $1.to_i64
      when /No\. of transaction checks\s*:\s*(\d+)/
        stats.tx_checks = $1.to_i64
      when /No\. of transaction aborts\s*:\s*(\d+)/
        stats.tx_aborts = $1.to_i64
      when /No\. of databanks currently open\s*:\s*(\d+)/
        stats.databanks_open = $1.to_i64
      when /Max number of databanks open concurrently\s*:\s*(\d+)/
        stats.databanks_max = $1.to_i64
      when /No\. of tables currently open\s*:\s*(\d+)/
        stats.tables_open = $1.to_i64
      when /Max number of tables open concurrently\s*:\s*(\d+)/
        stats.tables_max = $1.to_i64
      end
    end

    current.try { |b| stats.buffers << b }
    stats
  end
end
