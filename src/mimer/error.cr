module Mimer
  class Error < DB::Error
    getter mimer_code : Int32?

    def self.from_handle(handle : Pointer(LibMimer::Session) | Pointer(LibMimer::Statement), rc : Int32, context : String) : Error
      buf = Bytes.new(512)
      native_code = 0_i32
      LibMimer.MimerGetError8(handle.as(Pointer(Void)), pointerof(native_code), buf.to_unsafe, buf.size.to_u64)
      msg = String.new(buf.to_unsafe)
      msg = "(no message)" if msg.empty?
      err = new("#{context}: #{msg} [rc=#{rc}]")
      err.mimer_code = rc
      err
    end

    def self.from_rc(rc : Int32, context : String) : Error
      err = new("#{context} failed [rc=#{rc}]")
      err.mimer_code = rc
      err
    end

    protected def mimer_code=(@mimer_code)
    end
  end
end
