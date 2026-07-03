require "kemal"
require "json"

require "./sqlhosts"
require "./miminfo"

CACHE_MU = Mutex.new
CACHE    = {} of String => {Time, Miminfo::Stats}

def cached_stats(database : String) : Miminfo::Stats
  CACHE_MU.synchronize do
    if (entry = CACHE[database]?) && (Time.utc - entry[0]).total_seconds < 1.0
      return entry[1]
    end
  end
  stats = Miminfo.run(database)
  CACHE_MU.synchronize { CACHE[database] = {Time.utc, stats} }
  stats
end

get "/" do |env|
  env.response.content_type = "text/html"
  File.read(File.join(__DIR__, "..", "public", "index.html"))
end

get "/api/databases" do |env|
  env.response.content_type = "application/json"
  SqlHosts.databases.to_json
end

get "/api/stats" do |env|
  env.response.content_type = "application/json"
  db = env.params.query["db"]? || ""
  halt env, status_code: 400, response: %({"error":"db parameter required"}) if db.empty?
  begin
    cached_stats(db).to_json
  rescue ex
    halt env, status_code: 500, response: %({"error":#{ex.message.to_json}})
  end
end

Kemal.config.port = (ENV["PORT"]? || "3000").to_i
Kemal.run
