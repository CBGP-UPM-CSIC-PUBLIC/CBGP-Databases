require 'net/http'
require 'net/http/digest_auth'
require 'sparql/client'

module CBGP
  # Makes an HTTP error body safe to put in a message. Net::HTTP hands bodies
  # back as raw bytes (ASCII-8BIT); joining one that contains any non-ASCII
  # character (Virtuoso's messages quote the offending query text) with an
  # ordinary UTF-8 string raises Encoding::CompatibilityError - which is what
  # used to surface INSTEAD of Virtuoso's real error, e.g. a bad-escape
  # complaint about a search term. Returns a valid UTF-8 copy.
  def self.readable_http_body(body)
    body.to_s.dup.force_encoding(Encoding::UTF_8).scrub('?')
  end

  # What an unreachable store raises (refused, reset, timed out, no such
  # host), as opposed to an answer saying the query was wrong.
  def self.store_connection_errors
    errors = [Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH, Errno::ETIMEDOUT,
              Net::OpenTimeout, Net::ReadTimeout, SocketError, EOFError]
    errors << Net::HTTP::Persistent::Error if defined?(Net::HTTP::Persistent::Error)
    errors
  end

  # SPARQL::Client with readable errors. The gem raises
  # +MalformedQuery.new(response.body + " Processing query #{query}")+ for a 4xx/5xx
  # reply, and that String join is what blows up with the encoding error above,
  # hiding Virtuoso's message. Re-encoding the error body before the gem sees it
  # lets the original, informative exception through (Virtuoso's own message
  # plus the query it was processing). Successful replies are left untouched.
  class SparqlClient < SPARQL::Client
    def request(query, headers = {}, &block)
      super(query, headers) do |response|
        unless response.is_a?(Net::HTTPSuccess) || response.is_a?(Net::HTTPRedirection)
          response.instance_variable_set(:@body, CBGP.readable_http_body(response.body)) if response.body
        end
        block ? block.call(response) : response
      end
    rescue SPARQL::Client::ServerError, *CBGP.store_connection_errors => e
      # The store is down or failing (not a bad query, a 4xx). Several pages
      # carry on with an empty list when a query fails, so report it here,
      # where every read passes, and let the caller handle it as before.
      CBGP::FailureAlerts.store_problem(url.host, url.port, e)
      raise
    end
  end

  # A minimal SPARQL 1.1 Update client for Virtuoso.
  #
  # Virtuoso's SPARQL Update endpoint (+/sparql-auth+) requires HTTP Digest
  # authentication and always rejects Basic auth outright (401, no retry) -
  # confirmed live against a real Virtuoso 07.20 container, along with the
  # fact that no virtuoso.ini setting in this build exposes a way to accept
  # Basic auth instead. The +sparql-client+ gem (used for reads via
  # SPARQL::Client, unaffected by any of this - Virtuoso's plain +/sparql+
  # query endpoint needs no auth) has no Digest support, so this class exists
  # purely to cover the write path: probe for the WWW-Authenticate challenge,
  # compute the digest response via the net-http-digest_auth gem, and resend.
  #
  # Exposes the same #update(query) shape DATABASE_UPDATE/HISTORY_DATABASE_UPDATE
  # already had as SPARQL::Client instances under GraphDB, so call sites in
  # lib/queries.rb didn't need to change.
  class VirtuosoUpdateClient
    def initialize(endpoint:, user:, password:)
      @uri = URI(endpoint)
      @uri.user = user
      @uri.password = password
      @digest_auth = Net::HTTP::DigestAuth.new
    end

    def update(query)
      http = Net::HTTP.new(@uri.host, @uri.port)

      challenge = begin
        post(http, query)
      rescue *CBGP.store_connection_errors => e
        CBGP::FailureAlerts.store_problem(@uri.host, @uri.port, e)
        raise
      end
      raise "Virtuoso did not challenge for auth as expected (got #{challenge.code})" unless challenge.code == '401'

      auth_header = @digest_auth.auth_header(@uri, challenge['www-authenticate'], 'POST')
      response = post(http, query, auth_header)

      unless response.is_a?(Net::HTTPSuccess)
        raise "Virtuoso SPARQL Update failed: #{response.code} #{response.message}\n#{CBGP.readable_http_body(response.body)}"
      end

      response
    end

    # Matches SPARQL::Client#insert_data's shape (used by
    # delete_dataset_query to snapshot a CONSTRUCT result into the history
    # store) - reuses SPARQL::Client::Update::InsertData purely to serialize
    # +data+ into "INSERT DATA { GRAPH <...> {...} }" text, identical to what
    # ran under GraphDB, then sends it through the same digest-authenticated
    # #update above rather than SPARQL::Client's own (Basic-auth-only) HTTP
    # layer.
    #
    # @param data [RDF::Enumerable] triples to insert
    # @param graph [RDF::URI, String] target named graph
    def insert_data(data, graph:)
      update(SPARQL::Client::Update::InsertData.new(data, graph: graph).to_s)
    end

    private

    def post(http, query, auth_header = nil)
      req = Net::HTTP::Post.new(@uri)
      req['Authorization'] = auth_header if auth_header
      req.set_form_data('update' => query)
      http.request(req)
    end
  end
end
