module Axinom
  class BaseService
    include HTTParty

    default_timeout 15
    headers 'Content-Type' => 'application/json'

    CLIENT_ID = "11b7b432-362d-4a74-a0eb-3374ed8f4d17"
    CLIENT_SECRET = "ktYCbvV-6jpghH1j7X3TW3ZB"
    APPLICATION_ID = "298fdef2-7134-4f29-853a-e4eb4b86e639"
    STARLINK_API_URL = "https://tcs-sl-router.axprod.net/starlinkrouter/sandbox-client"

    attr_reader :opts

    def initialize(opts = {})
      @opts = opts || {}
    end

    def self.fetch_starlink_credentials
      begin
        response = HTTParty.get(STARLINK_API_URL, timeout: 10)

        if response.success?
          data = JSON.parse(response.body)
          {
            client_id: data['clientId'],
            router_id: data['routerId'],
            sandbox_id: data['sandboxId'],
            sandboxed: data['sandboxed']
          }
        else
          Rails.logger.error "Failed to fetch Starlink credentials: #{response.code}"
          { client_id: nil, router_id: nil }
        end
      rescue => e
        Rails.logger.error "Error fetching Starlink credentials: #{e.message}"
        { client_id: nil, router_id: nil }
      end
    end

    protected

    def execute_query(endpoint, query, variables, data_key)
      request_body = { query: query }
      request_body[:variables] = variables if variables.present?

      log_prefix = "[#{self.class.name}] #{data_key}"
      p "#{log_prefix} Request: #{request_body.to_json.truncate(500)}"

      request_headers = { 'Content-Type' => 'application/json' }
      request_headers['X-Router-Id'] = opts[:rid] if opts[:rid].present?
      request_headers['X-Client-Id'] = opts[:cid] if opts[:cid].present?

      begin
        response = HTTParty.post(
          endpoint,
          body: request_body.to_json,
          headers: request_headers,
          timeout: 15
        )

        p "#{log_prefix} Response: #{response.code} - #{response.body.truncate(500)}"

        handle_graphql_response(response, data_key)
      rescue Net::OpenTimeout, Net::ReadTimeout => e
        error_msg = "#{log_prefix} Timeout: #{e.message}"
        Rails.logger.error error_msg
        empty_response(data_key)
      rescue StandardError => e
        error_msg = "#{log_prefix} Error: #{e.message}"
        Rails.logger.error "#{error_msg}\n#{e.backtrace.join("\n")}"
        empty_response(data_key)
      end
    end

    def handle_graphql_response(response, data_key)
      unless response.success?
        error_msg = "HTTP #{response.code} error"
        Rails.logger.error "#{error_msg}: #{response.body.truncate(500)}"
        return empty_response(data_key)
      end

      begin
        json = JSON.parse(response.body)
      rescue JSON::ParserError => e
        error_msg = "JSON parse error: #{e.message}"
        Rails.logger.error "#{error_msg}: #{response.body.truncate(500)}"
        return empty_response(data_key)
      end

      if json['errors']
        error_msg = "GraphQL errors: #{json['errors'].map { |e| e['message'] }.join(', ')}"
        Rails.logger.error error_msg
        return empty_response(data_key)
      end

      data = json.dig('data', data_key.to_s)

      if data.nil?
        error_msg = "Missing '#{data_key}' data in response"
        Rails.logger.error "#{error_msg}: #{json}"
        return empty_response(data_key)
      end

      { data: data }
    end

    def empty_response(data_key)
      case data_key
      when :movie, :tvshow
        { data_key => {} }
      when :movies, :tvshows, :searchResults
        { list: [], page_info: {} }
      when :genres
        { genres: [], page_info: {} }
      else
        { data: nil }
      end
    end

    def validate_key(key)
      unless key =~ /^[a-zA-Z0-9_]+(:([a-zA-Z0-9_]+))*$/
        raise ArgumentError, "Key must match pattern ^\\w+(:\\w+)*$. Valid examples: user:settings, app:config:timeout, profile:theme"
      end
      true
    end

    def validate_scope(scope)
      valid_scopes = %w[USER PROFILE APPLICATION]
      unless valid_scopes.include?(scope.upcase)
        raise ArgumentError, "Scope must be one of: #{valid_scopes.join(', ')}"
      end
      true
    end
  end
end