# frozen_string_literal: true

# Development output: what a form posted, which widget each field got, which
# DOI is being fetched. Some of it is personal data (a DNI, a phone number,
# an address), and a server's log is kept longer, and read by more people,
# than the data it describes. So it is written only outside production, or
# when CBGP_DEBUG is turned on (1/true/yes/on; 0/false/no/off turns it off
# in development too). Errors, failure alerts and start-up messages are not
# debug output: they still use warn and always reach the log.
module CBGP
  module DebugLog
    ON = %w[1 true yes on].freeze

    def self.enabled?
      flag = ENV['CBGP_DEBUG'].to_s.strip.downcase
      return ON.include?(flag) unless flag.empty?

      ENV['RACK_ENV'] != 'production'
    end
  end
end

def debug_log(*messages)
  warn(*messages) if CBGP::DebugLog.enabled?
end
