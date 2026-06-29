require "db"

require "./mimer/lib_mimer"
require "./mimer/error"
require "./mimer/driver"
require "./mimer/connection"
require "./mimer/statement"
require "./mimer/result_set"

# Mimer SQL database driver for Crystal's crystal-db interface.
#
# Usage:
#   require "mimer"
#
#   DB.open("mimer://SYSADM:password@/mydb") do |db|
#     db.exec "CREATE TABLE t (id INTEGER, name NVARCHAR(100))"
#     db.exec "INSERT INTO t VALUES (?, ?)", 1, "hello"
#     db.query "SELECT id, name FROM t" do |rs|
#       rs.each do
#         id   = rs.read(Int32)
#         name = rs.read(String)
#         puts "#{id}: #{name}"
#       end
#     end
#   end
#
# Connection URI:
#   mimer://USER:PASSWORD@/DATABASE        # local database
#   mimer://USER:PASSWORD@SERVER/DATABASE  # network connection via server alias
module Mimer
  VERSION = "0.1.0"
end
