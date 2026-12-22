# frozen_string_literal: true

require 'json'
require 'rack/utils'
require_relative '../../lib/mcp/image_store'

# The HTTP face of the MCP layer (lib/mcp): one JSON-RPC endpoint, POST /mcp,
# for an agent (not a browser), so it sits outside the session login and is
# guarded by a shared bearer token instead. Deliberately minimal: the whole
# deployment lives behind the institute VPN; the token is the fail-closed
# backstop against a network misconfiguration.
module Mcp
  module Routes
    def self.registered(app)
      # Prepare what the tools keep about the ontology in the background, so the first question is as quick as the rest.
      Thread.new { Mcp::Records.warm_up } unless ENV['MCP_TOKEN'].to_s.strip.empty?

      app.post '/mcp' do
        content_type :json
        halt 503, { error: 'MCP is disabled: MCP_TOKEN is not configured on the server' }.to_json if ENV['MCP_TOKEN'].to_s.strip.empty?

        supplied = request.env['HTTP_AUTHORIZATION'].to_s.sub(/\ABearer\s+/i, '')
        halt 401, { error: 'Missing or invalid bearer token' }.to_json unless Rack::Utils.secure_compare(supplied, ENV['MCP_TOKEN'].to_s)

        payload = begin
          JSON.parse(request.body.read)
        rescue JSON::ParserError
          halt 400, Mcp::Server.error_response(nil, Mcp::Server::PARSE_ERROR, 'Invalid JSON').to_json
        end

        response = Mcp::Server.handle(payload)
        if response.nil?
          status 202
          body ''
        else
          JSON.generate(response)
        end
      end

      # A picture an MCP tool drew, by the link the tool gave (Mcp::ImageStore). No login and no token: the user's
      # browser opens it from the agent's chat, and the random UUID is the key (Mark's decision, 2026-12-22).
      app.get Mcp::ImageStore::ROUTE do |key|
        found = Mcp::ImageStore.find(key)
        halt 404, { 'Content-Type' => 'text/plain' }, 'There is no picture under this link.' if found == :missing
        if found == :expired
          halt 410, { 'Content-Type' => 'text/plain' },
               "This picture was deleted #{Mcp::ImageStore::RETENTION_DAYS} days after it was drawn. Ask the agent to draw it again."
        end

        headers 'X-Content-Type-Options' => 'nosniff'
        cache_control :private, max_age: 86_400 # a picture never changes, but it shows personal data: no shared caches
        send_file found, type: 'image/png', disposition: 'inline'
      end

      # Streamable HTTP lets a client open an event stream with GET; this
      # server never pushes anything, so say so plainly.
      app.get('/mcp') { halt 405, { 'Allow' => 'POST' }, 'MCP over POST only' }
    end
  end
end
