module SqlHosts
  PATH = "/etc/sqlhosts"

  def self.databases : Array(String)
    return [] of String unless File.exists?(PATH)

    result = [] of String
    section = :none

    File.each_line(PATH) do |line|
      stripped = line.strip
      next if stripped.empty? || stripped.starts_with?("--")

      case stripped
      when /^DEFAULT:/i  then section = :default; next
      when /^LOCAL:/i    then section = :local;   next
      when /^REMOTE:/i   then section = :remote;  next
      end

      next unless section == :local || section == :remote

      name = stripped.split(/\s+/).first?
      result << name if name && !name.empty?
    end

    result.uniq
  end
end
