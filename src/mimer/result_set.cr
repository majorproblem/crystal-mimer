module Mimer
  class ResultSet < DB::ResultSet
    @stmt : Pointer(LibMimer::Statement)
    @column_count : Int32
    @column_index : Int32
    @col_names : Array(String)?

    def initialize(statement : Statement, @stmt : Pointer(LibMimer::Statement), @column_count : Int32)
      super(statement)
      @column_index = 0
    end

    def move_next : Bool
      @column_index = 0
      rc = LibMimer.MimerFetch(@stmt)
      return false if rc == LibMimer::MIMER_NO_DATA
      raise Error.from_rc(rc, "MimerFetch") if rc < 0
      true
    end

    def column_count : Int32
      @column_count
    end

    def column_name(index : Int32) : String
      col_names[index]
    end

    def next_column_index : Int32
      @column_index
    end

    # Returns the value at the current column as the most natural Crystal type,
    # advancing the column index. NULL columns return nil.
    def read
      col = (@column_index + 1).to_i16
      @column_index += 1
      return nil if LibMimer.MimerIsNull(@stmt, col) > 0
      read_by_mimer_type(col, LibMimer.MimerColumnType(@stmt, col).abs)
    end

    private def read_by_mimer_type(col : Int16, col_type : Int32)
      case col_type
      when LibMimer::MIMER_NATIVE_BIGINT, LibMimer::MIMER_NATIVE_BIGINT_NULLABLE,
           LibMimer::MIMER_T_BIGINT, LibMimer::MIMER_T_UNSIGNED_BIGINT
        read_int64(col)
      when LibMimer::MIMER_NATIVE_INTEGER, LibMimer::MIMER_NATIVE_INTEGER_NULLABLE,
           LibMimer::MIMER_NATIVE_SMALLINT, LibMimer::MIMER_NATIVE_SMALLINT_NULLABLE,
           LibMimer::MIMER_T_INTEGER, LibMimer::MIMER_T_SMALLINT,
           LibMimer::MIMER_T_UNSIGNED_INTEGER, LibMimer::MIMER_T_UNSIGNED_SMALLINT
        read_int32(col)
      when LibMimer::MIMER_NATIVE_DOUBLE, LibMimer::MIMER_NATIVE_DOUBLE_NULLABLE,
           LibMimer::MIMER_T_DOUBLE
        read_float64(col)
      when LibMimer::MIMER_NATIVE_REAL, LibMimer::MIMER_NATIVE_REAL_NULLABLE,
           LibMimer::MIMER_T_REAL, LibMimer::MIMER_T_FLOAT
        read_float32(col)
      when LibMimer::MIMER_BOOLEAN
        LibMimer.MimerGetBoolean(@stmt, col) > 0
      when LibMimer::MIMER_BINARY, LibMimer::MIMER_BINARY_VARYING
        get_binary(col)
      else
        get_string8(col)
      end
    end

    private def read_int32(col : Int16) : Int32
      val = uninitialized Int32
      LibMimer.MimerGetInt32(@stmt, col, pointerof(val))
      val
    end

    private def read_int64(col : Int16) : Int64
      val = uninitialized Int64
      LibMimer.MimerGetInt64(@stmt, col, pointerof(val))
      val
    end

    private def read_float32(col : Int16) : Float32
      val = uninitialized Float32
      LibMimer.MimerGetFloat(@stmt, col, pointerof(val))
      val
    end

    private def read_float64(col : Int16) : Float64
      val = uninitialized Float64
      LibMimer.MimerGetDouble(@stmt, col, pointerof(val))
      val
    end

    # Type-specific overrides for explicit reads

    def read(type : Int32.class) : Int32
      col = consume_col
      raise Error.new("NULL value for non-nullable Int32") if null?(col)
      val = uninitialized Int32
      rc = LibMimer.MimerGetInt32(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetInt32") if rc < 0
      val
    end

    def read(type : Int32?.class) : Int32?
      col = consume_col
      return nil if null?(col)
      val = uninitialized Int32
      rc = LibMimer.MimerGetInt32(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetInt32") if rc < 0
      val
    end

    def read(type : Int64.class) : Int64
      col = consume_col
      raise Error.new("NULL value for non-nullable Int64") if null?(col)
      val = uninitialized Int64
      rc = LibMimer.MimerGetInt64(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetInt64") if rc < 0
      val
    end

    def read(type : Int64?.class) : Int64?
      col = consume_col
      return nil if null?(col)
      val = uninitialized Int64
      rc = LibMimer.MimerGetInt64(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetInt64") if rc < 0
      val
    end

    def read(type : Float32.class) : Float32
      col = consume_col
      raise Error.new("NULL value for non-nullable Float32") if null?(col)
      val = uninitialized Float32
      rc = LibMimer.MimerGetFloat(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetFloat") if rc < 0
      val
    end

    def read(type : Float32?.class) : Float32?
      col = consume_col
      return nil if null?(col)
      val = uninitialized Float32
      rc = LibMimer.MimerGetFloat(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetFloat") if rc < 0
      val
    end

    def read(type : Float64.class) : Float64
      col = consume_col
      raise Error.new("NULL value for non-nullable Float64") if null?(col)
      val = uninitialized Float64
      rc = LibMimer.MimerGetDouble(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetDouble") if rc < 0
      val
    end

    def read(type : Float64?.class) : Float64?
      col = consume_col
      return nil if null?(col)
      val = uninitialized Float64
      rc = LibMimer.MimerGetDouble(@stmt, col, pointerof(val))
      raise Error.from_rc(rc, "MimerGetDouble") if rc < 0
      val
    end

    def read(type : Bool.class) : Bool
      col = consume_col
      raise Error.new("NULL value for non-nullable Bool") if null?(col)
      rc = LibMimer.MimerGetBoolean(@stmt, col)
      raise Error.from_rc(rc, "MimerGetBoolean") if rc < 0
      rc != 0
    end

    def read(type : Bool?.class) : Bool?
      col = consume_col
      return nil if null?(col)
      rc = LibMimer.MimerGetBoolean(@stmt, col)
      raise Error.from_rc(rc, "MimerGetBoolean") if rc < 0
      rc != 0
    end

    def read(type : String.class) : String
      col = consume_col
      raise Error.new("NULL value for non-nullable String") if null?(col)
      get_string8(col)
    end

    def read(type : String?.class) : String?
      col = consume_col
      return nil if null?(col)
      get_string8(col)
    end

    def read(type : Bytes.class) : Bytes
      col = consume_col
      raise Error.new("NULL value for non-nullable Bytes") if null?(col)
      get_binary(col)
    end

    def read(type : Bytes?.class) : Bytes?
      col = consume_col
      return nil if null?(col)
      get_binary(col)
    end

    def read(type : Time.class) : Time
      col = consume_col
      raise Error.new("NULL value for non-nullable Time") if null?(col)
      parse_time(get_string8(col))
    end

    def read(type : Time?.class) : Time?
      col = consume_col
      return nil if null?(col)
      parse_time(get_string8(col))
    end

    protected def do_close
      LibMimer.MimerCloseCursor(@stmt)
      # End the Mimer statement handle after every cursor close so Mimer releases
      # its internal table reference. Without this, a prepared SELECT statement keeps
      # a schema lock that prevents subsequent DDL (DROP TABLE) on the same table,
      # even though the cursor is logically closed. The Statement will re-prepare on
      # next use.
      statement.as(Statement).release_mimer_stmt
      super
    end

    private def consume_col : Int16
      col = (@column_index + 1).to_i16
      @column_index += 1
      col
    end

    private def null?(col : Int16) : Bool
      LibMimer.MimerIsNull(@stmt, col) > 0
    end

    private def get_string8(col : Int16) : String
      # rc >= 0 means success; rc is the string length (Mimer always returns it).
      # rc == MIMER_TRUNCATION_ERROR (-24003) means the buffer was too small — resize.
      buflen = 4096
      loop do
        buf = Bytes.new(buflen)
        rc = LibMimer.MimerGetString8(@stmt, col, buf.to_unsafe, buflen.to_u64)
        return String.new(buf.to_unsafe) if rc >= 0
        raise Error.from_rc(rc, "MimerGetString8") if rc != -24003
        buflen *= 4
      end
    end

    private def get_binary(col : Int16) : Bytes
      # rc >= 0: rc is the number of bytes written.
      # rc == -24003: truncated, resize and retry.
      buflen = 16384
      loop do
        buf = Bytes.new(buflen)
        rc = LibMimer.MimerGetBinary(@stmt, col, buf.to_unsafe.as(Pointer(Void)), buflen.to_u64)
        return buf[0, rc] if rc >= 0
        raise Error.from_rc(rc, "MimerGetBinary") if rc != -24003
        buflen *= 4
      end
    end

    private def parse_time(str : String) : Time
      begin
        Time.parse(str, "%Y-%m-%d %H:%M:%S.%6N", Time::Location::UTC)
      rescue Time::Format::Error
        begin
          Time.parse(str, "%Y-%m-%d %H:%M:%S", Time::Location::UTC)
        rescue Time::Format::Error
          Time.parse(str, "%Y-%m-%d", Time::Location::UTC)
        end
      end
    end

    private def col_names : Array(String)
      @col_names ||= Array(String).new(@column_count) do |i|
        buf = Bytes.new(256)
        LibMimer.MimerColumnName8(@stmt, (i + 1).to_i16, buf.to_unsafe, buf.size.to_u64)
        String.new(buf.to_unsafe)
      end
    end
  end
end
