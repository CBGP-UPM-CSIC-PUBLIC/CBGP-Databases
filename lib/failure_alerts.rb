# frozen_string_literal: true

require 'socket'
require 'time'

module CBGP
  # Emails the people who look after this deployment when something goes
  # wrong: an error in a page, or a notification that could not be sent
  # (Mark, 2026-12-18: "If anything goes wrong, it should default to a
  # notification to me and Gonzalo"). The addresses are FAILURE_ALERT_TO in
  # .env, a comma-separated list; the nightly backup script reads the same
  # setting (docs/source/backup_and_migration.md), so there is one list of
  # who is told about failures.
  #
  # The same problem is emailed at most once an hour (per running app), and
  # the next email says how many times it happened in between: a database
  # that is down for an hour sends one email, not one per page view.
  #
  # An alert never raises: if it cannot be sent (no FAILURE_ALERT_TO, or the
  # mail server itself is the problem) it is written to the log, like every
  # alert is.
  #
  # Alerts are for the people who run the server, so they are in English and
  # do not use the ontology's interface text: the ontology may be the thing
  # that failed. They never include form contents or a page's query string,
  # which can hold personal data.
  module FailureAlerts
    THROTTLE_SECONDS = 3600
    BACKTRACE_LINES = 15
    MESSAGE_CHARACTERS = 500
    APP_ROOT = File.expand_path('..', __dir__)

    @sent = {} # signature => { at: Time, repeats: Integer }
    @mutex = Mutex.new

    def self.recipients
      ENV.fetch('FAILURE_ALERT_TO', '').split(',').map(&:strip).reject(&:empty?)
    end

    def self.reset!
      @mutex.synchronize { @sent.clear }
    end

    # Report a problem. +what+ is one line (the email's subject); +details+
    # are lines of text; +signature+ decides what counts as "the same
    # problem" for the once-an-hour rule. Returns :sent, :repeat (not
    # emailed: the same problem was emailed less than an hour ago),
    # :no_recipients or :failed.
    def self.report(what:, details: [], signature: what, now: Time.now)
      warn "[ALERT] #{what}"
      to = recipients
      if to.empty?
        warn '[ALERT] not emailed: FAILURE_ALERT_TO is not set'
        return :no_recipients
      end

      repeats = nil
      @mutex.synchronize do
        last = @sent[signature]
        if last && now - last[:at] < THROTTLE_SECONDS
          last[:repeats] += 1
          return :repeat
        end
        repeats = last ? last[:repeats] : 0
        @sent[signature] = { at: now, repeats: 0 }
      end

      MyHelpers._send_notification(to: to, subject: "[CBGP Databases] #{what}"[0, 200],
                                   message: body(what, details, repeats, now))
      :sent
    rescue StandardError => e
      warn "[ALERT] could not email the alert: #{e.class}: #{e.message}"
      :failed
    end

    # Report an error raised while serving a page. +context+ is a hash of
    # what to show about the request (page, account, ...).
    def self.report_exception(error, context: {}, now: Time.now)
      # A page that failed because the database is down: store_problem has
      # already reported the outage, so one outage sends one email, not two.
      return :store_already_reported if error.instance_variable_get(:@cbgp_store_reported)

      where = app_line(error)
      details = context.map { |k, v| "#{k}: #{v}" }
      details << "Error: #{error.class}: #{error.message.to_s[0, MESSAGE_CHARACTERS]}"
      details << ''
      details << 'Where (most recent call first):'
      details.concat(Array(error.backtrace).first(BACKTRACE_LINES).map { |l| "  #{l.sub("#{APP_ROOT}/", '')}" })
      report(what: "Error: #{error.class} in #{where || 'unknown place'}", details: details,
             signature: "#{error.class}@#{where}", now: now)
    end

    # A store (Virtuoso) that did not answer, or answered with a server
    # error. Only the kind of error is reported, never its message: Virtuoso
    # quotes the query, which can hold the values searched for or saved.
    def self.store_problem(host, port, error, now: Time.now)
      error.instance_variable_set(:@cbgp_store_reported, true) unless error.frozen?
      report(what: "The database at #{host}:#{port} is not working",
             details: ["Error: #{error.class}",
                       'Pages that need it fail or show empty lists until it works again.',
                       'Check that its container is running: docker compose ps'],
             signature: "store:#{host}:#{port}", now: now)
    end

    # The first line of the backtrace that is this application's own code,
    # as "file:line" relative to the application folder.
    def self.app_line(error)
      line = Array(error.backtrace).find { |l| l.start_with?(APP_ROOT) && !l.include?('/vendor/') }
      line && line.sub("#{APP_ROOT}/", '').sub(/:in .*\z/, '')
    end

    def self.body(what, details, repeats, now)
      lines = [what, '']
      lines << "When: #{now.utc.iso8601} (UTC)"
      lines << "Server: #{Socket.gethostname} (#{defined?(APP_BASE_URL) ? APP_BASE_URL : 'no APP_BASE_URL'})"
      if repeats.positive?
        lines << "This problem also happened #{repeats} more time(s) since the last email about it, " \
                 'which were not emailed.'
      end
      lines << ''
      lines.concat(details)
      lines << ''
      lines << 'The same problem is emailed at most once an hour. Everything is also in the application log.'
      lines.join("\n")
    end
  end
end
