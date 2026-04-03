module Axinom
  class CatalogService < BaseService
    include GraphqlFragments

    attr_accessor :personalization

    base_uri 'https://api-tcs-catalog-service.hosted.eu.axinom.cloud/graphql'

    def search(search_term, relation_type: nil, per_page: nil, cursor: nil, filters: {})
      condition = {}
      condition[:fullTextMatchesPrefix] = search_term if search_term.present?
      condition[:relationType] = relation_type if relation_type.present?
      condition[:genreIdsContains] = filters[:genre_ids] if filters[:genre_ids].present?

      query = <<~GQL
        #{GraphqlFragments::MOVIE_BASE_FRAGMENT}
        #{GraphqlFragments::MOVIE_IMAGES_FRAGMENT}
        #{GraphqlFragments::TVSHOW_BASE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_IMAGES_FRAGMENT}
        #{GraphqlFragments::PAGE_INFO_FRAGMENT}

        query($condition: SearchResultCondition, $per_page: Int, $cursor: Cursor) {
          searchResults(
            condition: $condition,
            first: $per_page,
            after: $cursor
          ) {
            nodes {
              id
              length
              genreIds
              genreTitles
              movieId
              tvshowId
              rating
              releasedYear
              relationType
              fullText
              movie {
                ...MovieBaseFragment
                ...MovieImagesFragment
              }
              tvshow {
                ...TvshowBaseFragment
                ...TvshowImagesFragment
              }
            }
            pageInfo {
              ...PageInfoFragment
            }
          }
        }
      GQL

      variables = {
        condition: condition,
        per_page: per_page
      }

      variables[:cursor] = cursor if cursor.present?

      result = execute_query(query, variables, :searchResults)
      process_search_result(result)
    end

    def get_all_genres
      query = <<~GQL
        query {
          genres {
            nodes {
              id
              title
              orderNo
            }
          }
        }
      GQL

      execute_query(query, nil, :genres)
    end

    def get_movie_detail(id, user_id = nil)
      query = <<~GQL
        #{GraphqlFragments::MOVIE_BASE_FRAGMENT}
        #{GraphqlFragments::MOVIE_IMAGES_FRAGMENT}
        #{GraphqlFragments::MOVIE_VIDEOS_FRAGMENT}
        #{GraphqlFragments::GENRE_FRAGMENT}
        #{GraphqlFragments::MOVIE_GENRES_FRAGMENT}

        query($id: String!) {
          movie(id: $id) {
            ...MovieBaseFragment
            ...MovieGenresFragment
            ...MovieVideosFragment
            ...MovieImagesFragment
          }
        }
      GQL

      variables = { id: id }
      result = execute_query(query, variables, :movie)

      if user_id.present? && result[:data].present?
        user_data = get_user_movie_data(user_id, "movie", id)
        result[:data]['isFavorited'] = user_data[:is_favorited]
        result[:data]['watchDuration'] = user_data[:watch_duration]
      end

      result
    end

    def get_tv_detail(id, user_id = nil)
      query = <<~GQL
        #{GraphqlFragments::TVSHOW_BASE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_IMAGES_FRAGMENT}
        #{GraphqlFragments::TVSHOW_VIDEOS_FRAGMENT}
        #{GraphqlFragments::SEASON_BASE_FRAGMENT}
        #{GraphqlFragments::EPISODE_BASE_FRAGMENT}
        #{GraphqlFragments::EPISODE_IMAGES_FRAGMENT}
        #{GraphqlFragments::EPISODE_VIDEOS_FRAGMENT}
        #{GraphqlFragments::TVSHOW_SEASONS_FRAGMENT}
        #{GraphqlFragments::GENRE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_GENRES_FRAGMENT}

        query($id: String!) {
          tvshow(id: $id) {
            ...TvshowBaseFragment
            ...TvshowGenresFragment
            ...TvshowVideosFragment
            ...TvshowImagesFragment
            ...TvshowSeasonsFragment
          }
        }
      GQL

      variables = { id: id }
      result = execute_query(query, variables, :tvshow)

      if user_id.present? && result[:data].present?
        tvshow_data = get_user_tvshow_data(user_id)
        is_favorited = tvshow_data[:favorites].find { |ts| ts.first == id}.present?
        watch_history = tvshow_data[:episode_watch_history]
        result[:data]['isFavorited'] = is_favorited
        if result[:data]['seasons'] && result[:data]['seasons']['nodes']
          result[:data]['seasons']['nodes'].each do |season|
            season['episodes']['nodes'].each do |episode|
              episode_history = watch_history.find { |item| item['id'] == episode['id'] }
              episode['watchDuration'] = episode_history ? episode_history['position_seconds'] : 0
            end
          end
        end
      end

      result
    end

    def get_movies(per_page: nil, cursor: nil, ids: [], tags: nil)
      condition = {}
      condition[:idIsIn] = ids if ids.present?
      condition[:tagsContainsInsensitive] = tags if tags.present?

      query = <<~GQL
        #{GraphqlFragments::PAGE_INFO_FRAGMENT}
        #{GraphqlFragments::MOVIE_BASE_FRAGMENT}
        #{GraphqlFragments::MOVIE_IMAGES_FRAGMENT}
        #{GraphqlFragments::MOVIE_GENRES_IDS_FRAGMENT}
        query($per_page: Int, $cursor: Cursor, $condition: MovieCondition) {
          movies(
            first: $per_page,
            after: $cursor,
            condition: $condition
          ) {
            nodes {
              ...MovieBaseFragment
              ...MovieImagesFragment
              ...MovieGenresIdsFragment
            }
            pageInfo {
              ...PageInfoFragment
            }
          }
        }
      GQL

      variables = {}
      variables[:per_page] = per_page if per_page.present?
      variables[:cursor] = cursor if cursor.present?
      variables[:condition] = condition if condition.present?

      execute_query(query, variables, :movies)
    end

    def get_episodes(per_page: nil, cursor: nil, ids: [])
      condition = {}
      condition[:idIsIn] = ids if ids.present?

      query = <<~GQL
        #{GraphqlFragments::PAGE_INFO_FRAGMENT}
        #{GraphqlFragments::EPISODE_BASE_FRAGMENT}
        #{GraphqlFragments::EPISODE_IMAGES_FRAGMENT}
        #{GraphqlFragments::TVSHOW_BASE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_IMAGES_FRAGMENT}
        #{GraphqlFragments::GENRE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_GENRES_FRAGMENT}
        query($per_page: Int, $cursor: Cursor, $condition: EpisodeCondition) {
          episodes(
            first: $per_page,
            after: $cursor,
            condition: $condition
          ) {
            nodes {
              ...EpisodeBaseFragment
              ...EpisodeImagesFragment
              season {
                tvshow {
                  ...TvshowBaseFragment
                  ...TvshowGenresFragment
                  ...TvshowImagesFragment
                }
              }
            }
            pageInfo {
              ...PageInfoFragment
            }
          }
        }
      GQL

      variables = {}
      variables[:per_page] = per_page if per_page.present?
      variables[:cursor] = cursor if cursor.present?
      variables[:condition] = condition if condition.present?

      execute_query(query, variables, :episodes)
    end

    def get_tvshows(per_page: nil, cursor: nil, ids: [])
      condition = {}
      condition[:idIsIn] = ids if ids.present?

      query = <<~GQL
        #{GraphqlFragments::PAGE_INFO_FRAGMENT}
        #{GraphqlFragments::TVSHOW_BASE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_IMAGES_FRAGMENT}
        query($per_page: Int, $cursor: Cursor, $condition: TvshowCondition) {
          tvshows(
            first: $per_page,
            after: $cursor,
            condition: $condition
          ) {
            nodes {
              ...TvshowBaseFragment
              ...TvshowImagesFragment
              genres {
                nodes {
                  genreId
                }
              }
            }
            pageInfo {
              ...PageInfoFragment
            }
          }
        }
      GQL

      variables = { }
      variables[:per_page] = per_page if per_page.present?
      variables[:cursor] = cursor if cursor.present?
      variables[:condition] = condition if condition.present?

      execute_query(query, variables, :tvshows)
    end

    def get_contents_by_genre(genre_id, content_type: :both, per_page: nil, cursor: nil)
      fragments = [GraphqlFragments::PAGE_INFO_FRAGMENT]

      if content_type == :movies || content_type == :both
        fragments << GraphqlFragments::MOVIE_BASE_FRAGMENT
        fragments << GraphqlFragments::MOVIE_IMAGES_FRAGMENT
        fragments << GraphqlFragments::MOVIE_VIDEOS_FRAGMENT
      end

      if content_type == :tvshows || content_type == :both
        fragments << GraphqlFragments::TVSHOW_BASE_FRAGMENT
        fragments << GraphqlFragments::TVSHOW_IMAGES_FRAGMENT
        fragments << GraphqlFragments::TVSHOW_VIDEOS_FRAGMENT
      end

      content_fields = []

      if content_type == :movies || content_type == :both
        if per_page
          content_fields << <<~GQL
            movieGenres(first: $per_page, after: $cursor) {
              nodes {
                movie {
                  ...MovieBaseFragment
                  ...MovieImagesFragment
                  ...MovieVideosFragment
                }
              }
              pageInfo {
                ...PageInfoFragment
              }
            }
          GQL
        else
          content_fields << <<~GQL
            movieGenres {
              nodes {
                movie {
                  ...MovieBaseFragment
                  ...MovieImagesFragment
                  ...MovieVideosFragment
                }
              }
            }
          GQL
        end
      end

      if content_type == :tvshows || content_type == :both
        if per_page
          content_fields << <<~GQL
            tvshowGenres(first: $per_page, after: $cursor) {
              nodes {
                tvshow {
                  ...TvshowBaseFragment
                  ...TvshowImagesFragment
                  ...TvshowVideosFragment
                }
              }
              pageInfo {
                ...PageInfoFragment
              }
            }
          GQL
        else
          content_fields << <<~GQL
            tvshowGenres {
              nodes {
                tvshow {
                  ...TvshowBaseFragment
                  ...TvshowImagesFragment
                  ...TvshowVideosFragment
                }
              }
            }
          GQL
        end
      end

      query = <<~GQL
        #{fragments.join("\n")}

        query($genre_id: String! #{', $per_page: Int, $cursor: Cursor' if per_page}) {
          genre(id: $genre_id) {
            #{content_fields.join("\n")}
          }
        }
      GQL

      variables = { genre_id: genre_id }
      if per_page
        variables[:per_page] = per_page
        variables[:cursor] = cursor if cursor.present?
      end

      result = execute_query(query, variables, :genre)
      process_genre_contents_result(result, content_type)
    end

    def get_movies_by_genre(genre_id, per_page: 10, cursor: nil)
      result = get_contents_by_genre(genre_id, content_type: :movies, per_page: per_page, cursor: cursor)
      result[:movies] || { list: [], page_info: {} }
      movies_result = result[:movies] || { list: [], page_info: {} }
      organized_data = organize_contents_by_alphabet(movies_result[:list])
      {
        list: movies_result[:list],
        page_info: movies_result[:page_info],
        organized_by_alphabet: organized_data
      }
    end

    def get_tvshows_by_genre(genre_id, per_page: 10, cursor: nil)
      result = get_contents_by_genre(genre_id, content_type: :tvshows, per_page: per_page, cursor: cursor)
      tvshow_result = result[:tvshows] || { list: [], page_info: {} }
      organized_data = organize_contents_by_alphabet(tvshow_result[:list])
      {
        list: tvshow_result[:list],
        page_info: tvshow_result[:page_info],
        organized_by_alphabet: organized_data
      }
    end

    private

    def execute_query(query, variables, data_key)
      super(self.class.base_uri, query, variables, data_key)
    end

    def process_genre_contents_result(result, content_type)
      response = {}
      p "Processing genre contents result: #{result.inspect}"
      if result.nil?
        p "Result is nil"
      end
      if result[:genre].nil?
        p "No genre data found in result"
      end

      if content_type == :movies || content_type == :both
        movie_genres = result[:genre]['movieGenres']

        if movie_genres
          movie_nodes = movie_genres['nodes'] || []
          movies = movie_nodes.map { |node| node['movie'] }.compact

          p "Found #{movies.count} movies in genre"
          p "First movie: #{movies.first.inspect}" if movies.any?

          response[:movies] = {
            list: movies,
            page_info: movie_genres['pageInfo'] || {}
          }
        else
          p "No movieGenres found in genre response"
          response[:movies] = { list: [], page_info: {} }
        end
      end

      if content_type == :tvshows || content_type == :both
        tvshow_genres = result[:genre]['tvshowGenres']

        if tvshow_genres
          tvshow_nodes = tvshow_genres['nodes'] || []
          tvshows = tvshow_nodes.map { |node| node['tvshow'] }.compact

          p "Found #{tvshows.count} tvshows in genre"
          p "First tvshow: #{tvshows.first.inspect}" if tvshows.any?

          response[:tvshows] = {
            list: tvshows,
            page_info: tvshow_genres['pageInfo'] || {}
          }
        else
          p "No tvshowGenres found in genre response"
          response[:tvshows] = { list: [], page_info: {} }
        end
      end

      response
    end

    def organize_contents_by_alphabet(data)
      organized_data = {}

      ('A'..'Z').each { |letter| organized_data[letter] = [] }

      organized_data['#'] = []
      organized_data['0-9'] = []

      data.each do |item|
        title = item['title'].to_s
        first_char = title[0]&.upcase

        if ('0'..'9').include?(first_char)
          organized_data['0-9'] << item
        elsif ('A'..'Z').include?(first_char)
          organized_data[first_char] << item
        else
          organized_data['#'] << item
        end
      end

      organized_data.each do |letter, contents|
        organized_data[letter] = contents.sort_by { |item| item['title'].to_s.downcase }
      end

      organized_data
    end

    def process_search_result(result)
      return result if result[:error] || !result[:data]

      search_data = result[:data]

      all_contents = []

      if search_data['nodes']
        search_data['nodes'].each do |node|
          if node['movie']
            all_contents << node['movie']
          elsif node['tvshow']
            all_contents << node['tvshow']
          end
        end
      end

      organized_data = organize_contents_by_alphabet(all_contents)

      result[:data] = {
        'node' => organized_data
      }

      result
    end

    def get_user_movie_data(user_id, content_type, id)
      begin
        favorites = personalization.get_favorites(user_id, content_type)
        watch_history = personalization.get_watch_history(user_id, content_type)

        is_favorited = favorites.any? { |fav| fav[0] == id }
        movie_watch_record = watch_history.find { |record| record['id'] == id }
        watch_duration = movie_watch_record ? movie_watch_record['position_seconds'].to_i : 0
        {
          is_favorited: is_favorited,
          watch_duration: watch_duration
        }
      rescue => e
        Rails.logger.error "Failed to get user movie data for user #{user_id}, id #{id}: #{e.message}"
        {
          is_favorited: false,
          watch_duration: 0
        }
      end
    end

    def get_user_tvshow_data(user_id, tvshow_ids: [], episode_ids: [])
      user_data = personalization.get_user_tvshow_contents(user_id)
      return user_data if tvshow_ids.blank? && episode_ids.blank?

      favorites = user_data[:favorites]
      episode_watch_history = user_data[:episode_watch_history]

      result = {
        tvshows: {},
        episodes: {}
      }

      Array(tvshow_ids).each do |tvshow_id|
        is_favorited = favorites.any? { |fav| fav[0] == tvshow_id }
        result[:tvshows][tvshow_id] = {
          is_favorited: is_favorited
        }
      end

      Array(episode_ids).each do |episode_id|
        episode_history = episode_watch_history.find { |item| item['id'] == episode_id }
        watch_duration = episode_history ? episode_history['position_seconds'] : 0
        result[:episodes][episode_id] = {
          watch_duration: watch_duration
        }
      end

      result
    end
  end
end