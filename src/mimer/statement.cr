module Mimer
  class Statement < DB::Statement
    @stmt : Pointer(LibMimer::Statement)
    @column_count : Int32
    @is_unprepared : Bool  # DDL/TCL that cannot go through prepare

    def initialize(connection : Connection, command : String)
      @stmt = Pointer(LibMimer::Statement).null
      @column_count = 0
      @is_unprepared = false
      super(connection, command)

      stmt = Pointer(LibMimer::Statement).null
      rc = LibMimer.MimerBeginStatement8(connection.session, command.to_unsafe,
        LibMimer::MIMER_FORWARD_ONLY, pointerof(stmt))

      if rc == LibMimer::MIMER_STATEMENT_CANNOT_BE_PREPARED
        @is_unprepared = true
        return
      end

      raise Error.from_handle(connection.session, rc, "MimerBeginStatement8") if rc < 0
      @stmt = stmt
      col_count = LibMimer.MimerColumnCount(@stmt)
      @column_count = col_count >= 0 ? col_count : 0
    end

    # Called from ResultSet#do_close so Mimer releases its internal table reference.
    # The handle is re-created on next perform_query/perform_exec call.
    def release_mimer_stmt
      return if @stmt.null?
      stmt = @stmt
      LibMimer.MimerEndStatement(pointerof(stmt))
      @stmt = Pointer(LibMimer::Statement).null
      @column_count = 0
    end

    protected def perform_query(args : Enumerable) : DB::ResultSet
      if @is_unprepared
        raise Error.new("Cannot use query on a DDL/TCL statement: #{command}")
      end
      ensure_prepared
      bind_args(args)
      rc = LibMimer.MimerOpenCursor(@stmt)
      raise Error.from_handle(mimer_conn.session, rc, "MimerOpenCursor") if rc < 0
      ResultSet.new(self, @stmt, @column_count)
    end

    protected def perform_exec(args : Enumerable) : DB::ExecResult
      if @is_unprepared
        rc = LibMimer.MimerExecuteStatement8(mimer_conn.session, command.to_unsafe)
        raise Error.from_handle(mimer_conn.session, rc, "MimerExecuteStatement8") if rc < 0
        return DB::ExecResult.new(rows_affected: 0_i64, last_insert_id: 0_i64)
      end
      ensure_prepared
      bind_args(args)
      rc = LibMimer.MimerExecute(@stmt)
      raise Error.from_handle(mimer_conn.session, rc, "MimerExecute") if rc < 0
      rows = rc > 0 ? rc.to_i64 : 0_i64
      last_id = fetch_sequence_value
      release_mimer_stmt
      DB::ExecResult.new(rows_affected: rows, last_insert_id: last_id)
    end

    protected def do_close
      super
      return if @stmt.null?
      stmt = @stmt
      LibMimer.MimerEndStatement(pointerof(stmt))
      @stmt = Pointer(LibMimer::Statement).null
    end

    private def ensure_prepared
      return unless @stmt.null?
      stmt = Pointer(LibMimer::Statement).null
      rc = LibMimer.MimerBeginStatement8(mimer_conn.session, command.to_unsafe,
        LibMimer::MIMER_FORWARD_ONLY, pointerof(stmt))
      raise Error.from_handle(mimer_conn.session, rc, "MimerBeginStatement8") if rc < 0
      @stmt = stmt
      col_count = LibMimer.MimerColumnCount(@stmt)
      @column_count = col_count >= 0 ? col_count : 0
    end

    private def mimer_conn : Connection
      connection.as(Connection)
    end

    private def fetch_sequence_value : Int64
      return 0_i64 if @stmt.null?
      val = 0_i64
      rc = LibMimer.MimerGetSequenceInt64(@stmt, pointerof(val))
      rc >= 0 ? val : 0_i64
    end

    private def bind_args(args : Enumerable)
      args.each_with_index do |arg, i|
        bind_arg((i + 1).to_i16, arg)
      end
    end

    private def bind_arg(parno : Int16, value : Nil)
      LibMimer.MimerSetNull(@stmt, parno)
    end

    private def bind_arg(parno : Int16, value : Int32)
      LibMimer.MimerSetInt32(@stmt, parno, value)
    end

    private def bind_arg(parno : Int16, value : Int64)
      LibMimer.MimerSetInt64(@stmt, parno, value)
    end

    private def bind_arg(parno : Int16, value : Int16)
      LibMimer.MimerSetInt32(@stmt, parno, value.to_i32)
    end

    private def bind_arg(parno : Int16, value : Int8)
      LibMimer.MimerSetInt32(@stmt, parno, value.to_i32)
    end

    private def bind_arg(parno : Int16, value : Float32)
      LibMimer.MimerSetFloat(@stmt, parno, value)
    end

    private def bind_arg(parno : Int16, value : Float64)
      LibMimer.MimerSetDouble(@stmt, parno, value)
    end

    private def bind_arg(parno : Int16, value : Bool)
      LibMimer.MimerSetBoolean(@stmt, parno, value ? 1 : 0)
    end

    private def bind_arg(parno : Int16, value : String)
      LibMimer.MimerSetString8(@stmt, parno, value.to_unsafe)
    end

    private def bind_arg(parno : Int16, value : Bytes)
      LibMimer.MimerSetBinary(@stmt, parno, value.to_unsafe.as(Pointer(Void)), value.size.to_u64)
    end

    private def bind_arg(parno : Int16, value : Time)
      str = value.to_s("%Y-%m-%d %H:%M:%S.%6N")
      LibMimer.MimerSetString8(@stmt, parno, str.to_unsafe)
    end

    private def bind_arg(parno : Int16, value)
      LibMimer.MimerSetString8(@stmt, parno, value.to_s.to_unsafe)
    end
  end
end
