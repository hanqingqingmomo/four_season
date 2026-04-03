module Axinom
  class PersonalizationService < BaseService

    attr_accessor :catalog

    base_uri 'https://personalization.service.eu.axinom.net/graphql'

    ENTITLEMENT_ENDPOINT = "https://api-tcs-entitlement-service.hosted.eu.axinom.cloud/graphql"
    PERSONALIZATION_ENDPOINT = "https://personalization.service.eu.axinom.net/graphql"
    WATCH_HISTORY_TVSHOW =  "user:preferences:watch_history:tvshow"
    WATCH_HISTORY_EPISODE = "user:preferences:watch_history:episode"
    WATCH_HISTORY_MOVIE = "user:preferences:watch_history:movie"
    FAVORITE_MOVIE      = "user:preferences:favorites:movie"
    FAVORITE_TVSHOW     = "user:preferences:favorites:tvshow"

    TOKEN_ERROR_MSG = "Failed to get token"

    def get_user_personalization_token(user_id = "User111")
      mutation = {
        query: <<~GQL.squish
          mutation GenerateUserAccessToken {
            generateUserAuthorizationToken(
              input: {
                sessionKey: "#{user_id}",
                applicationId: "#{BaseService::APPLICATION_ID}"
              }
            ) {
              accessToken
              expiresInSeconds
              tokenType
            }
          }
        GQL
      }.to_json

      request_headers = { 'Content-Type' => 'application/json' }
      request_headers['X-Router-Id'] = opts[:rid] if opts[:rid].present?
      request_headers['X-Client-Id'] = opts[:cid] if opts[:cid].present?

      response = HTTParty.post(
        ENTITLEMENT_ENDPOINT,
        body: mutation,
        headers: request_headers
      )

      if response.code == 200 && response.parsed_response['data']
        token_data = response.parsed_response['data']['generateUserAuthorizationToken']
        {
          access_token: token_data['accessToken'],
          expires_in: token_data['expiresInSeconds'],
          token_type: token_data['tokenType']
        }
      else
        Rails.logger.error "Failed to get user personalization token: #{response.parsed_response}"
        nil
      end
    end

    def set_personalization_key(user_id, scope, key, value)
      validate_scope(scope)
      validate_key(key)

      token_result = get_user_personalization_token(user_id)
      return { error: TOKEN_ERROR_MSG } unless token_result

      mutation = {
        query: <<~GQL.squish,
          mutation SetKey($input: SetKeyInput!) {
            setKey(input: $input) {
              acknowledged
              insertedCount
              updatedCount
            }
          }
        GQL
        variables: {
          input: {
            scope: scope.upcase,
            key: key,
            value: value
          }
        }
      }.to_json

      execute_personalization_request(token_result[:access_token], mutation, "setKey")
    end

    def get_personalization_keys(user_id, scope, keys)
      validate_scope(scope)
      Array(keys).each { |key| validate_key(key) }

      token_result = get_user_personalization_token(user_id)
      return { error: TOKEN_ERROR_MSG } unless token_result

      query = {
        query: <<~GQL.squish,
          query GetKey($input: GetKeyInput!) {
            getKey(input: $input) {
              data {
                key
                value
              }
            }
          }
        GQL
        variables: {
          input: {
            scope: scope.upcase,
            keys: Array(keys)
          }
        }
      }.to_json

      execute_personalization_request(token_result[:access_token], query, "getKey")
    end

    def delete_personalization_key(user_id, scope, key)
      validate_scope(scope)
      validate_key(key)

      token_result = get_user_personalization_token(user_id)
      return { error: TOKEN_ERROR_MSG } unless token_result

      mutation = {
        query: <<~GQL.squish,
          mutation DeleteKey($input: DeleteKeyInput!) {
            deleteKey(input: $input) {
              acknowledged
              deletedCount
            }
          }
        GQL
        variables: {
          input: {
            scope: scope.upcase,
            key: key
          }
        }
      }.to_json

      execute_personalization_request(token_result[:access_token], mutation, "deleteKey")
    end

    def batch_set_personalization_keys(user_id, scope, key_value_pairs)
      validate_scope(scope)

      key_value_pairs.each do |key, value|
        validate_key(key)
      end

      results = {}
      key_value_pairs.each do |key, value|
        results[key] = set_personalization_key(user_id, scope, key, value)
      end

      results
    end

    def get_all_personalization_keys_by_pattern(user_id, scope, key_pattern = nil)
      validate_scope(scope)

      if key_pattern.nil?
        return { error: "Key pattern is required or implement known keys list" }
      end

      validate_key(key_pattern)

      token_result = get_user_personalization_token(user_id)
      return { error: TOKEN_ERROR_MSG } unless token_result

      query = {
        query: <<~GQL.squish,
          query GetKeysByPattern($input: GetKeysByPatternInput!) {
            getKeysByPattern(input: $input) {
              data {
                key
                value
              }
            }
          }
        GQL
        variables: {
          input: {
            scope: scope.upcase,
            pattern: key_pattern
          }
        }
      }.to_json

      execute_personalization_request(token_result[:access_token], query, "getKeysByPattern")
    end

    def set_user_preference(user_id, preference_type, value)
      key = "user:preferences:#{preference_type}"
      set_personalization_key(user_id, "USER", key, value)
    end

    def get_user_preference(user_id, preference_type)
      key = "user:preferences:#{preference_type}"
      result = get_personalization_keys(user_id, "USER", [key])

      if result[:data] && result[:data]['getKey'] && result[:data]['getKey']['data']
        data = result[:data]['getKey']['data'].find { |item| item['key'] == key }
        data['value'] if data
      else
        nil
      end
    end

    def add_to_favorites(user_id, content_type, content_id)
      current_favorites = get_user_preference(user_id, "favorites:#{content_type}") || []

      existing_index = current_favorites.find_index { |item| item[0] == content_id }

      if existing_index
        current_favorites[existing_index] = [content_id, Time.now.utc.iso8601]
        action = "updated"
      else
        current_favorites << [content_id, Time.now.utc.iso8601]
        action = "added"
      end

      set_user_preference(user_id, "favorites:#{content_type}", current_favorites)
      { success: true, action: action }
    end

    def remove_from_favorites(user_id, content_type, content_id)
      current_favorites = get_user_preference(user_id, "favorites:#{content_type}") || []

      initial_count = current_favorites.size
      current_favorites.reject! { |item| item[0] == content_id }

      if initial_count > current_favorites.size
        set_user_preference(user_id, "favorites:#{content_type}", current_favorites)
        { success: true, action: "removed" }
      else
        { success: false, action: "not_found" }
      end
    end

    def get_favorites(user_id, content_type)
      get_user_preference(user_id, "favorites:#{content_type}") || []
    end

    def get_favorites_list(user_id, genre_id)
      movie_favorites = get_favorites(user_id, 'movie').map { |id, time| [id, time, 'movie'] }
      tvshow_favorites = get_favorites(user_id, 'tvshow').map { |id, time| [id, time, 'tvshow'] }

      all_favorites = movie_favorites + tvshow_favorites

      return [] if all_favorites.blank?

      sorted_favorites = all_favorites.sort_by { |item| Time.parse(item[1]) }.reverse

      movie_ids = movie_favorites.map { |item| item[0] }
      tvshow_ids = tvshow_favorites.map { |item| item[0] }
      contents = []

      if movie_ids.any?
        movies_result = catalog.get_movies(ids: movie_ids)
        movies = movies_result.dig(:data, "nodes") || []
        if genre_id.present?
           movies = movies.select do |movie|
            movie_genres_edges = movie.dig('genres', 'edges') || []
            movie_genres = movie_genres_edges.map { |edge| edge.dig('node', 'genreId') }
            movie_genres.any? { |genre| genre == genre_id }
          end
        end
        contents.concat(movies)
      end

      if tvshow_ids.any?
        tvshows_result = catalog.get_tvshows(ids: tvshow_ids)
        tvshows = tvshows_result.dig(:data, "nodes") || []
        if genre_id.present?
          tvshows = tvshows.select do |tvshow|
            tvshow_genres = tvshow.dig('genres', 'nodes') || []
            tvshow_genres.any? { |genre| genre['genreId'] == genre_id }
          end
        end
        contents.concat(tvshows)
      end

      content_map = {}
      contents.each do |content|
        content_map[content['id']] = content
      end

      result_nodes = sorted_favorites.map do |content_id, favorited_at, content_type|
        content = content_map[content_id]
        if content
          content.merge(
            'favorited_at' => favorited_at,
            'is_favorited' => true,
            'content_type' => content_type
          )
        else
          nil
        end
      end.compact

      { data: { nodes: result_nodes } }
    end

    def continue_watching(user_id, limit = 30)
      keys = [
        WATCH_HISTORY_MOVIE,
        WATCH_HISTORY_EPISODE
      ]

      history_result = get_personalization_keys(user_id, "USER", keys)

      movie_history = []
      episode_history = []

      if history_result[:data] && history_result[:data]['getKey'] && history_result[:data]['getKey']['data']
        data = history_result[:data]['getKey']['data']

        movie_data = data.find { |item| item['key'] == WATCH_HISTORY_MOVIE }
        episode_data = data.find { |item| item['key'] == WATCH_HISTORY_EPISODE }

        movie_history = movie_data ? movie_data['value'] : []
        episode_history = episode_data ? episode_data['value'] : []
      end

      return { data: { nodes: [] } } if movie_history.blank? && episode_history.blank?

      all_watch_history = []

      movie_history.each do |item|
        next unless item.is_a?(Hash) && item['id']

        all_watch_history << {
          id: item['id'],
          content_type: 'movie',
          position_seconds: item['position_seconds'] || 0,
          last_watched_at: item['last_watched_at'],
          progress_percentage: 0
        }
      end

      tvshow_episodes = {}

      episode_history.each do |item|
        next unless item.is_a?(Hash) && item['id'] && item['tvshow_id']

        tvshow_id = item['tvshow_id']
        current_time = Time.parse(item['last_watched_at']) rescue Time.at(0)

        if tvshow_episodes[tvshow_id].nil? ||
           (Time.parse(tvshow_episodes[tvshow_id][:last_watched_at]) rescue Time.at(0)) < current_time
          tvshow_episodes[tvshow_id] = {
            id: item['id'],
            content_type: 'episode',
            position_seconds: item['position_seconds'] || 0,
            last_watched_at: item['last_watched_at'],
            progress_percentage: 0
          }
        end
      end

      all_watch_history.concat(tvshow_episodes.values)

      sorted_history = all_watch_history.sort_by { |item| Time.parse(item[:last_watched_at]) rescue Time.at(0) }.reverse

      limited_history = sorted_history.first(limit)

      return { data: { nodes: [] } } if limited_history.blank?

      movie_ids = limited_history.select { |item| item[:content_type] == 'movie' }.map { |item| item[:id] }
      episode_ids = limited_history.select { |item| item[:content_type] == 'episode' }.map { |item| item[:id] }

      contents = {}

      if movie_ids.any?
        movies_result = catalog.get_movies(ids: movie_ids)
        movies = movies_result.dig(:data, "nodes") || []
        movies.each do |movie|
          contents["movie_#{movie['id']}"] = movie
        end
      end

      if episode_ids.any?
        episodes_result = catalog.get_episodes(ids: episode_ids)
        episodes = episodes_result.dig(:data, "nodes") || []
        episodes.each do |episode|
          contents["episode_#{episode['id']}"] = episode
        end
      end

      result_nodes = limited_history.map do |history_item|
        content_key = "#{history_item[:content_type]}_#{history_item[:id]}"
        content = contents[content_key]

        next unless content

        if history_item[:content_type] == 'movie'
          length_minutes = content['length'].to_i
          duration_seconds = length_minutes * 60
        else # episode
          length_minutes = content['length'].to_i
          duration_seconds = length_minutes * 60
        end

        progress_percentage = if duration_seconds > 0
          [(history_item[:position_seconds].to_f / duration_seconds * 100).round(2), 100].min
        else
          0
        end

        result = {
          'id' => history_item[:id],
          'content_type' => history_item[:content_type],
          'position_seconds' => history_item[:position_seconds],
          'progress_percentage' => progress_percentage,
          'last_watched_at' => history_item[:last_watched_at],
          'duration_seconds' => duration_seconds
        }

        content.each do |key, value|
          result[key] = value unless result.key?(key)
        end

        result
      end.compact

      { data: { nodes: result_nodes } }
    end

    def add_to_watch_history(user_id, content_type, content_id, position_seconds = 0)
      current_history = get_user_preference(user_id, "watch_history:#{content_type}") || []

      tvshow_id = nil
      season_id = nil

      if content_type == 'episode'
        episode_result = catalog.get_episodes(ids: [content_id])
        episode = episode_result.dig(:data, "nodes")&.first
        if episode
          tvshow_id = episode.dig('season', 'tvshowId')
          season_id = episode['seasonId']
        end
      end

      existing_index = current_history.index { |item| item['id'] == content_id }

      if existing_index
        current_history[existing_index] = {
          'id' => content_id,
          'position_seconds' => position_seconds,
          'last_watched_at' => Time.now.utc.iso8601
        }
        current_history[existing_index]['tvshow_id'] = tvshow_id if tvshow_id.present?
        current_history[existing_index]['season_id'] = season_id if season_id.present?
      else
        data = {
          'id' => content_id,
          'position_seconds' => position_seconds,
          'last_watched_at' => Time.now.utc.iso8601
        }
        data['tvshow_id'] = tvshow_id if tvshow_id.present?
        data['season_id'] = season_id if season_id.present?
        current_history.unshift(data)
      end

      set_user_preference(user_id, "watch_history:#{content_type}", current_history)
      { success: true }
    end

    def get_watch_history(user_id, content_type)
      get_user_preference(user_id, "watch_history:#{content_type}") || []
    end

    def clear_watch_history(user_id, content_type)
      set_user_preference(user_id, "watch_history:#{content_type}", [])
      { success: true }
    end

    def get_user_tvshow_contents(user_id)
      keys = [
        FAVORITE_TVSHOW,
        WATCH_HISTORY_EPISODE
      ]

      result = get_personalization_keys(user_id, "USER", keys)

      if result[:data] && result[:data]['getKey'] && result[:data]['getKey']['data']
        data = result[:data]['getKey']['data']

        favorites_data = data.find { |item| item['key'] == FAVORITE_TVSHOW }
        episode_watch_data = data.find { |item| item['key'] == WATCH_HISTORY_EPISODE }

        {
          favorites: favorites_data ? favorites_data['value'] : [],
          episode_watch_history: episode_watch_data ? episode_watch_data['value'] : []
        }
      else
        {
          favorites: [],
          episode_watch_history: []
        }
      end
    end

    def get_user_movie_contents(user_id)
      keys = [
        FAVORITE_MOVIE,
        WATCH_HISTORY_MOVIE
      ]

      result = get_personalization_keys(user_id, "USER", keys)

      if result[:data] && result[:data]['getKey'] && result[:data]['getKey']['data']
        data = result[:data]['getKey']['data']

        favorites_data = data.find { |item| item['key'] == FAVORITE_MOVIE }
        movie_watch_data = data.find { |item| item['key'] == WATCH_HISTORY_MOVIE }

        {
          favorites: favorites_data ? favorites_data['value'] : [],
          movie_watch_history: movie_watch_data ? movie_watch_data['value'] : []
        }
      else
        {
          favorites: [],
          movie_watch_history: []
        }
      end
    end

    def get_all_favorites(user_id)
      keys = [FAVORITE_MOVIE, FAVORITE_TVSHOW]

      result = get_personalization_keys(user_id, "USER", keys)

      unless result[:data] && result[:data]['getKey'] && result[:data]['getKey']['data']
        return { movies: [], tvshows: [] }
      end

      data = result[:data]['getKey']['data']

      movie_favorites_data = data.find { |item| item['key'] == FAVORITE_MOVIE }
      tvshow_favorites_data = data.find { |item| item['key'] == FAVORITE_TVSHOW }

      movie_favorites = movie_favorites_data ? movie_favorites_data['value'] : []
      tvshow_favorites = tvshow_favorites_data ? tvshow_favorites_data['value'] : []

      {
        movies: movie_favorites,
        tvshows: tvshow_favorites
      }
    end

    private

    def execute_personalization_request(token, body, operation)
      log_prefix = "[AxinomPersonalization] #{operation}"
      Rails.logger.info "#{log_prefix} Request: #{body.truncate(500)}"

      request_headers = {
        'Content-Type' => 'application/json',
        'Authorization' => "Bearer #{token}"
      }
      request_headers['X-Router-Id'] = opts[:rid] if opts[:rid].present?
      request_headers['X-Client-Id'] = opts[:cid] if opts[:cid].present?

      begin
        response = HTTParty.post(
          PERSONALIZATION_ENDPOINT,
          body: body,
          headers: request_headers,
          timeout: 15
        )

        Rails.logger.info "#{log_prefix} Response: #{response.code} - #{response.body.truncate(500)}"

        handle_personalization_response(response)
      rescue Net::OpenTimeout, Net::ReadTimeout => e
        error_msg = "#{log_prefix} Timeout: #{e.message}"
        Rails.logger.error error_msg
        { error: error_msg }
      rescue StandardError => e
        error_msg = "#{log_prefix} Error: #{e.message}"
        Rails.logger.error "#{error_msg}\n#{e.backtrace.join("\n")}"
        { error: error_msg }
      end
    end

    def handle_personalization_response(response)
      unless response.success?
        error_msg = "HTTP #{response.code} error"
        Rails.logger.error "#{error_msg}: #{response.body.truncate(500)}"
        return { error: error_msg }
      end

      begin
        json = JSON.parse(response.body)
      rescue JSON::ParserError => e
        error_msg = "JSON parse error: #{e.message}"
        Rails.logger.error "#{error_msg}: #{response.body.truncate(500)}"
        return { error: error_msg }
      end

      if json['errors']
        error_msg = "GraphQL errors: #{json['errors'].map { |e| e['message'] }.join(', ')}"
        Rails.logger.error error_msg
        return { error: error_msg, graphql_errors: json['errors'] }
      end

      { data: json['data'] }
    end
  end
end