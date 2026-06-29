@[Link("mimerapi", ldflags: "-L/usr/local/lib")]
lib LibMimer
  # Opaque handle types matching mimerapi.h struct pointers
  type Session   = Void
  type Statement = Void
  type Lob       = Void

  # Return codes (mimerrors.h)
  MIMER_SUCCESS   =   0_i32
  MIMER_NO_DATA   = 100_i32  # returned by MimerFetch at end of result set
  MIMER_LOGIN_FAILURE = 90_i32

  # MimerEndTransaction operation codes
  MIMER_COMMIT   = 0_i32
  MIMER_ROLLBACK = 1_i32

  # MimerBeginTransaction operation codes
  MIMER_TRANS_READWRITE = 0x0_i32
  MIMER_TRANS_READONLY  = 0x4_i32

  # MimerBeginStatement cursor type flags
  MIMER_FORWARD_ONLY = 0x0_i32
  MIMER_SCROLLABLE   = 0x1_i32

  # MimerColumnType / MimerParameterType codes (from mimerapi.h)
  MIMER_CHARACTER         =  1_i32
  MIMER_DECIMAL           =  2_i32
  MIMER_INTEGER           =  3_i32
  MIMER_FLOAT             =  4_i32
  MIMER_T_INTEGER                 =  6_i32
  MIMER_T_SMALLINT                =  7_i32
  MIMER_T_FLOAT                   =  8_i32
  MIMER_T_REAL                    =  9_i32
  MIMER_T_DOUBLE                  = 10_i32
  MIMER_CHARACTER_VARYING         = 11_i32
  MIMER_DATE                      = 12_i32
  MIMER_TIME                      = 13_i32
  MIMER_TIMESTAMP                 = 14_i32
  MIMER_T_BIGINT                  = 32_i32
  MIMER_T_UNSIGNED_INTEGER        = 29_i32
  MIMER_T_UNSIGNED_SMALLINT       = 30_i32
  MIMER_T_UNSIGNED_BIGINT         = 33_i32
  MIMER_BINARY                    = 34_i32
  MIMER_BINARY_VARYING            = 35_i32
  MIMER_BLOB                      = 37_i32
  MIMER_CLOB                      = 38_i32
  MIMER_NCHAR                     = 39_i32
  MIMER_NCHAR_VARYING             = 40_i32
  MIMER_BOOLEAN                   = 42_i32
  MIMER_NATIVE_SMALLINT           = 47_i32
  MIMER_NATIVE_SMALLINT_NULLABLE  = 48_i32
  MIMER_NATIVE_INTEGER            = 49_i32
  MIMER_NATIVE_INTEGER_NULLABLE   = 50_i32
  MIMER_NATIVE_BIGINT             = 51_i32
  MIMER_NATIVE_BIGINT_NULLABLE    = 52_i32
  MIMER_NATIVE_REAL               = 53_i32
  MIMER_NATIVE_REAL_NULLABLE      = 54_i32
  MIMER_NATIVE_DOUBLE             = 55_i32
  MIMER_NATIVE_DOUBLE_NULLABLE    = 56_i32
  MIMER_UUID                      = 8104_i32

  # Error codes from mimerrors.h
  MIMER_SQL_NULL_VALUE              = -24002_i32
  MIMER_STATEMENT_CANNOT_BE_PREPARED = -24005_i32

  # Session lifecycle
  fun MimerBeginSession8(db : UInt8*, user : UInt8*, pass : UInt8*, session : Session**) : Int32
  fun MimerEndSession(session : Session**) : Int32
  fun MimerPing(session : Session*) : Int32

  # Transaction control
  fun MimerBeginTransaction(session : Session*, tmode : Int32) : Int32
  fun MimerEndTransaction(session : Session*, tend : Int32) : Int32

  # Statement lifecycle
  fun MimerBeginStatement8(session : Session*, sql : UInt8*, ptype : Int32, stmt : Statement**) : Int32
  fun MimerEndStatement(stmt : Statement**) : Int32

  # Execution
  fun MimerExecute(stmt : Statement*) : Int32
  fun MimerExecuteStatement8(session : Session*, sql : UInt8*) : Int32

  # Cursor
  fun MimerOpenCursor(stmt : Statement*) : Int32
  fun MimerCloseCursor(stmt : Statement*) : Int32
  fun MimerFetch(stmt : Statement*) : Int32

  # Metadata
  fun MimerColumnCount(stmt : Statement*) : Int32
  fun MimerColumnName8(stmt : Statement*, colno : Int16, buf : UInt8*, buflen : LibC::SizeT) : Int32
  fun MimerColumnType(stmt : Statement*, colno : Int16) : Int32
  fun MimerParameterCount(stmt : Statement*) : Int32
  fun MimerIsNull(stmt : Statement*, colno : Int16) : Int32

  # Get column values (1-indexed)
  fun MimerGetString8(stmt : Statement*, colno : Int16, buf : UInt8*, buflen : LibC::SizeT) : Int32
  fun MimerGetInt32(stmt : Statement*, colno : Int16, val : Int32*) : Int32
  fun MimerGetInt64(stmt : Statement*, colno : Int16, val : Int64*) : Int32
  fun MimerGetDouble(stmt : Statement*, colno : Int16, val : Float64*) : Int32
  fun MimerGetFloat(stmt : Statement*, colno : Int16, val : Float32*) : Int32
  fun MimerGetBoolean(stmt : Statement*, colno : Int16) : Int32
  fun MimerGetBinary(stmt : Statement*, colno : Int16, buf : Void*, buflen : LibC::SizeT) : Int32
  fun MimerGetSequenceInt64(stmt : Statement*, val : Int64*) : Int32

  # Set parameter values (1-indexed)
  fun MimerSetString8(stmt : Statement*, parno : Int16, val : UInt8*) : Int32
  fun MimerSetInt32(stmt : Statement*, parno : Int16, val : Int32) : Int32
  fun MimerSetInt64(stmt : Statement*, parno : Int16, val : Int64) : Int32
  fun MimerSetDouble(stmt : Statement*, parno : Int16, val : Float64) : Int32
  fun MimerSetFloat(stmt : Statement*, parno : Int16, val : Float32) : Int32
  fun MimerSetBoolean(stmt : Statement*, parno : Int16, val : Int32) : Int32
  fun MimerSetNull(stmt : Statement*, parno : Int16) : Int32
  fun MimerSetBinary(stmt : Statement*, parno : Int16, val : Void*, len : LibC::SizeT) : Int32

  # Error details
  fun MimerGetError8(handle : Void*, error_code : Int32*, buf : UInt8*, buflen : LibC::SizeT) : Int32

  # API version
  fun MimerAPIVersion : UInt8*
end
