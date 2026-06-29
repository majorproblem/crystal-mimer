module Mimer
  class Driver < DB::Driver
    class Builder < DB::ConnectionBuilder
      def initialize(@uri : URI, @options : DB::Connection::Options)
      end

      def build : DB::Connection
        Connection.new(@uri, @options)
      end
    end

    def connection_builder(uri : URI) : DB::ConnectionBuilder
      params = HTTP::Params.parse(uri.query || "")
      Builder.new(uri, connection_options(params))
    end
  end
end

DB.register_driver("mimer", Mimer::Driver)
