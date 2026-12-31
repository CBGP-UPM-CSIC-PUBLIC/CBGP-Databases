# frozen_string_literal: true

module CBGP
  # What makes the pages look like one institution's: the logo, the footer of
  # every page, and links of its own on the administrators' dashboard. All
  # three come from the deployment, named in the environment, never from code:
  #
  #   SITE_LOGO                  an image file, or an http(s) address
  #   SITE_FOOTER_FILE           an HTML fragment, shown at the foot of every page (the login page too)
  #   SITE_DASHBOARD_LINKS_FILE  an HTML fragment, shown on the administrators' dashboard only
  #
  # Paths may be relative to the application folder. The files are read on
  # every request, so an edit needs no restart. The HTML is put in the page as
  # it is (not escaped, not run as ERB): whoever can write these files already
  # runs the server. A file that cannot be used is logged once, and the page
  # falls back to what it shows when the setting is empty.
  module Branding
    ROOT = File.expand_path('..', __dir__)
    LOGO_ROUTE = '/branding/logo'
    DEFAULT_LOGO = '/images/logo_CBGP.jpg'
    IMAGE_TYPES = { '.jpg' => 'image/jpeg', '.jpeg' => 'image/jpeg', '.png' => 'image/png', '.gif' => 'image/gif',
                    '.webp' => 'image/webp', '.svg' => 'image/svg+xml' }.freeze

    @mutex = Mutex.new
    @warned = {}

    class << self
      # The address for the logo's <img>.
      def logo_src
        value = ENV['SITE_LOGO'].to_s.strip
        return value if value.match?(%r{\Ahttps?://}i)

        logo_file ? LOGO_ROUTE : DEFAULT_LOGO
      end

      # The configured image file, or nil (none set, an address, or unusable).
      def logo_file
        value = ENV['SITE_LOGO'].to_s.strip
        return if value.empty? || value.match?(%r{\Ahttps?://}i)

        file = usable_file('SITE_LOGO', value)
        return file if file.nil? || logo_type(file)

        warn_once("SITE_LOGO: #{file} is not an image type I know (#{IMAGE_TYPES.keys.join(', ')})")
      end

      def logo_type(file)
        IMAGE_TYPES[File.extname(file).downcase]
      end

      def footer_html
        fragment('SITE_FOOTER_FILE', ENV['SITE_FOOTER_FILE'])
      end

      def dashboard_links_html
        fragment('SITE_DASHBOARD_LINKS_FILE', ENV['SITE_DASHBOARD_LINKS_FILE'])
      end

      def reset!
        @mutex.synchronize { @warned = {} }
      end

      private

      def fragment(setting, value)
        value = value.to_s.strip
        return if value.empty?

        file = usable_file(setting, value)
        file && decode(File.binread(file))
      rescue SystemCallError => e
        warn_once("#{setting}: #{e.message}")
      end

      def usable_file(setting, value)
        file = File.expand_path(value, ROOT)
        return file if File.file?(file) && File.readable?(file)

        warn_once("#{setting}: cannot read #{file}")
      end

      # UTF-8, or what a Windows editor saves (Windows-1252): never guessed by a library.
      def decode(bytes)
        utf8 = bytes.dup.force_encoding(Encoding::UTF_8)
        return utf8.delete_prefix("\uFEFF") if utf8.valid_encoding?

        bytes.force_encoding(Encoding::Windows_1252).encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
      end

      # Always nil, so callers can return it.
      def warn_once(message)
        @mutex.synchronize do
          return if @warned[message]

          @warned[message] = true
        end
        warn "[BRANDING] #{message}"
        nil
      end
    end
  end
end
