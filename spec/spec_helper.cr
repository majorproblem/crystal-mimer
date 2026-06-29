require "spec"
require "../src/mimer"

# Set these environment variables to run integration tests against a live instance:
#   MIMER_DATABASE  - database name (default: "testdb")
#   MIMER_USER      - ident name   (default: "SYSADM")
#   MIMER_PASSWORD  - password     (default: "SYSADM")
MIMER_DATABASE = ENV.fetch("MIMER_DATABASE", "testdb")
MIMER_USER     = ENV.fetch("MIMER_USER", "SYSADM")
MIMER_PASSWORD = ENV.fetch("MIMER_PASSWORD", "SYSADM")
MIMER_URL      = "mimer://#{MIMER_USER}:#{MIMER_PASSWORD}@/#{MIMER_DATABASE}"

def with_db(&)
  DB.open(MIMER_URL) { |db| yield db }
end
