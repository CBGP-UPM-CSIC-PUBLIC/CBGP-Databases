# frozen_string_literal: true

require 'fileutils'
require 'securerandom'
require 'base64'

module Mcp
  # The pictures the MCP tools draw (timelines, charts), kept on this server so the agent can give the user a short
  # link that keeps working. An MCP image block is not enough on its own: Hermes saves it in a cache it clears, so
  # after a page reload the chat showed only a file name (found 2026-12-22). A link in the chat text survives that.
  #
  # The link is the application's address (APP_BASE_URL) + /mcp/images/<random UUID>.png. Mark decided
  # (2026-12-22) that anyone who has the link may open it, without a login: the UUID is the key (122 random bits)
  # and the server is reachable only through the institute VPN. The link is short on purpose: Hermes has been
  # seen to garble long links (germplasm.net, 2026-12-10). Pictures are deleted after RETENTION_DAYS (Mark: one
  # year), because they show personal data.
  #
  # Keeping a picture must never fail a tool call: without an address or a writable folder the tool attaches the
  # image block as before, logs why, and sends a failure alert.
  module ImageStore
    RETENTION_DAYS = 365
    PATH_PREFIX = '/mcp/images/'
    UUID = '\h{8}-\h{4}-\h{4}-\h{4}-\h{12}'
    # The route's pattern (Sinatra anchors it itself, and refuses anchors).
    ROUTE = %r{/mcp/images/(#{UUID})\.png}
    KEY = /\A#{UUID}\z/
    DEFAULT_DIR = File.expand_path('../../mcp-images', __dir__)
    PRUNE_EVERY_SECONDS = 3600

    module_function

    # True for the one kind of path the route serves: what the login filter lets through (app/controllers/routes.rb).
    def path?(path)
      path.to_s.match?(/\A#{ROUTE}\z/)
    end

    # Where the pictures are kept: MCP_IMAGE_DIR, or mcp-images/ in the application folder (Docker mounts a host
    # folder there, so they survive a new container).
    def dir
      configured = ENV['MCP_IMAGE_DIR'].to_s.strip
      configured.empty? ? DEFAULT_DIR : configured
    end

    # The address people use to reach this deployment. Read from the environment, not APP_BASE_URL's
    # localhost default: a link to localhost would be useless to the user.
    def base_url
      ENV['APP_BASE_URL'].to_s.strip.chomp('/')
    end

    # @param png [String] the picture's bytes
    # @return [String, nil] its link, or nil when it could not be kept
    def save(png, now: Time.now)
      return unavailable('APP_BASE_URL is not set, so there is no address to link to') if base_url.empty?

      key = SecureRandom.uuid
      path = File.join(dir, "#{key}.png")
      FileUtils.mkdir_p(dir)
      File.binwrite("#{path}.tmp", png)
      File.rename("#{path}.tmp", path) # nobody can fetch a half-written picture
      prune(now)
      "#{base_url}#{PATH_PREFIX}#{key}.png"
    rescue SystemCallError, IOError => e
      FileUtils.rm_f("#{path}.tmp") if path
      unavailable("the folder #{dir} is not writable (#{e.class.name.split('::').last})")
    end

    # @return [String, Symbol] the file's path, or :missing, or :expired (and then it is deleted)
    def find(key, now: Time.now)
      return :missing unless key.to_s.match?(KEY)

      path = File.join(dir, "#{key.downcase}.png")
      return :missing unless File.file?(path)
      return path unless expired?(path, now)

      FileUtils.rm_f(path)
      :expired
    end

    # Deletes pictures older than RETENTION_DAYS, at most once an hour (it runs after a save).
    def prune(now = Time.now)
      return if @pruned_at && now - @pruned_at < PRUNE_EVERY_SECONDS

      @pruned_at = now
      Dir.glob(File.join(dir, '*.png')).each { |path| FileUtils.rm_f(path) if expired?(path, now) }
    rescue SystemCallError
      nil
    end

    def expired?(path, now)
      File.mtime(path) < now - (RETENTION_DAYS * 86_400)
    end

    # What a tool sends for a picture: the link when it was kept, else the image itself.
    # @return [Array(String, Hash)] [link, nil] or [nil, image block]; [nil, nil] without a picture
    def deliver(png)
      return [nil, nil] unless png

      url = save(png)
      url ? [url, nil] : [nil, { type: 'image', data: Base64.strict_encode64(png), mimeType: 'image/png' }]
    end

    # The sentence telling the model how to give the link to the user. The ready-made markdown is there to be
    # copied, not retyped.
    def link_note(url, alt)
      "The picture is saved on the server for #{RETENTION_DAYS / 365} year. Put it in your answer with this exact line: " \
        "![#{alt}](#{url}) and below it the same link as text, for downloading the PNG. Copy the link exactly as given."
    end

    def unavailable(reason)
      warn "[MCP] picture not kept on the server: #{reason}; attached to the result instead"
      CBGP::FailureAlerts.report(what: 'An MCP picture could not be kept on the server',
                                 details: ["Reason: #{reason}", 'The picture was attached to the result instead, and disappears from the chat after a reload.'],
                                 signature: "mcp-image-store: #{reason}") if defined?(CBGP::FailureAlerts)
      nil
    end
  end
end
