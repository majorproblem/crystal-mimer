module Mimer
  class Connection < DB::Connection
    getter session : Pointer(LibMimer::Session)

    def initialize(uri : URI, options : DB::Connection::Options)
      @session = Pointer(LibMimer::Session).null
      super(options)

      db_name = uri.path.lchop('/')
      user = uri.user || ""
      password = uri.password || ""

      # Support mimer://user:pass@server/database for network connections
      if (host = uri.host) && !host.empty?
        db_name = "#{host}/#{db_name}"
      end

      session = Pointer(LibMimer::Session).null
      rc = LibMimer.MimerBeginSession8(db_name.to_unsafe, user.to_unsafe, password.to_unsafe, pointerof(session))
      raise Error.new("Authentication failed (rc=#{rc})") if rc == LibMimer::MIMER_LOGIN_FAILURE
      raise Error.from_rc(rc, "MimerBeginSession8") if rc < 0
      @session = session
    end

    def build_prepared_statement(query) : DB::Statement
      Statement.new(self, query)
    end

    def build_unprepared_statement(query) : DB::Statement
      Statement.new(self, query)
    end

    # Override transaction hooks to use Mimer C API instead of SQL BEGIN/COMMIT/ROLLBACK
    def perform_begin_transaction
      rc = LibMimer.MimerBeginTransaction(@session, LibMimer::MIMER_TRANS_READWRITE)
      raise Error.from_handle(@session, rc, "MimerBeginTransaction") if rc < 0
    end

    def perform_commit_transaction
      rc = LibMimer.MimerEndTransaction(@session, LibMimer::MIMER_COMMIT)
      raise Error.from_handle(@session, rc, "MimerEndTransaction COMMIT") if rc < 0
    end

    def perform_rollback_transaction
      LibMimer.MimerEndTransaction(@session, LibMimer::MIMER_ROLLBACK)
    end

    def ping : Bool
      LibMimer.MimerPing(@session) >= 0
    end

    # Commit any implicit read transaction when connection is returned to the pool.
    # This prevents lingering read transactions from blocking subsequent DDL on the same table.
    def after_release
      LibMimer.MimerEndTransaction(@session, LibMimer::MIMER_COMMIT)
    end

    protected def do_close
      super
      return if @session.null?
      session = @session
      LibMimer.MimerEndSession(pointerof(session))
      @session = Pointer(LibMimer::Session).null
    end
  end
end
