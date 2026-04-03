module Axinom
  class SuperCollectionService < CatalogService
    attr_accessor :personalization

    MOVIE_HOME = "movies-home"
    TVSHOW_HOME = "tv-show-home"
    ALL_HOME = "all-home"

    def get_home_collection(
      key,
      per_page: 20,
      cursor: nil,
      user_id: nil,
      collection_id: nil,
      exclude_collection_id: nil
    )
      result =
        case key
        when MOVIE_HOME
          get_super_collection(MOVIE_HOME, per_page: per_page, cursor: cursor)
        when TVSHOW_HOME
          get_super_collection(TVSHOW_HOME, per_page: per_page, cursor: cursor)
        else
          get_super_collection(ALL_HOME, per_page: per_page, cursor: cursor)
        end
        filtered_data = result.deep_dup
        if collection_id.present?
          filtered_data[:data]["items"]["nodes"].select! do |node|
            node["collection"]["id"]== collection_id
          end
        end

        if collection_id.blank? && exclude_collection_id.present?
          filtered_data[:data]["items"]["nodes"].select! do |node|
            node["collection"]["id"] != exclude_collection_id
          end
        end
      if collection_id.present?
        process_super_collection_result(filtered_data, user_id: user_id)
      else
        process_super_collection_result(filtered_data)
      end
    end

    def get_all_super_collections(per_page: 50, cursor: nil)
      query = <<~GQL
        #{GraphqlFragments::PAGE_INFO_FRAGMENT}

        query($per_page: Int, $cursor: Cursor) {
          superCollections(first: $per_page, after: $cursor) {
            nodes {
              id
              key
              title
              description
            }
            pageInfo {
              ...PageInfoFragment
            }
          }
        }
      GQL

      variables = { per_page: per_page }
      variables[:cursor] = cursor if cursor.present?

      execute_query(query, variables, :superCollections)
    end

    def get_all_home_custom_query(per_page: 20, cursor: nil)
      query = <<~GQL
        query($per_page: Int, $cursor: Cursor) {
          superCollectionByKey(key: "all-home") {
            items(orderBy: ORDER_NO_ASC, first: $per_page, after: $cursor) {
              nodes {
                collection {
                  id
                  title
                  description
                  synopsis
                  tags
                }
                superCollection {
                  id
                  items {
                    edges {
                      node {
                        id
                      }
                    }
                  }
                }
              }
            }
          }
        }
      GQL

      variables = { per_page: per_page }
      variables[:cursor] = cursor if cursor.present?

      execute_query(query, variables, :superCollectionByKey)
    end

    def get_collection_by_id(collection_id, per_page: 20, cursor: nil)
      query = <<~GQL
        #{GraphqlFragments::PAGE_INFO_FRAGMENT}
        #{GraphqlFragments::MOVIE_BASE_FRAGMENT}
        #{GraphqlFragments::MOVIE_IMAGES_FRAGMENT}
        #{GraphqlFragments::TVSHOW_BASE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_IMAGES_FRAGMENT}

        query($collection_id: String!, $per_page: Int, $cursor: Cursor) {
          collection(id: $collection_id) {
            id
            title
            description
            synopsis
            tags
            items(first: $per_page, after: $cursor) {
              nodes {
                id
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
        }
      GQL

      variables = { collection_id: collection_id, per_page: per_page }
      variables[:cursor] = cursor if cursor.present?

      execute_query(query, variables, :collection)
    end

    private

    def get_super_collection(key, per_page: 20, cursor: nil)
      query = <<~GQL
        #{GraphqlFragments::PAGE_INFO_FRAGMENT}
        #{GraphqlFragments::MOVIE_BASE_FRAGMENT}
        #{GraphqlFragments::MOVIE_IMAGES_FRAGMENT}
        #{GraphqlFragments::TVSHOW_BASE_FRAGMENT}
        #{GraphqlFragments::TVSHOW_IMAGES_FRAGMENT}

        query($key: String!, $per_page: Int, $cursor: Cursor) {
          superCollectionByKey(key: $key) {
            id
            title
            description
            items(orderBy: ORDER_NO_ASC, first: $per_page, after: $cursor) {
              nodes {
                id
                orderNo
                collection {
                  id
                  title
                  description
                  synopsis
                  tags
                  items {
                    nodes {
                      id
                      movie {
                        ...MovieBaseFragment
                        ...MovieImagesFragment
                      }
                      tvshow {
                        ...TvshowBaseFragment
                        ...TvshowImagesFragment
                      }
                    }
                  }
                }
              }
              pageInfo {
                ...PageInfoFragment
              }
            }
          }
        }
      GQL

      variables = { key: key, per_page: per_page }
      variables[:cursor] = cursor if cursor.present?

      execute_query(query, variables, :superCollectionByKey)
    end

    def process_super_collection_result(result, user_id: nil)
      return { collections: [], page_info: {} } if result.nil?

      super_collection_data = result[:superCollectionByKey] || result[:data]
      return { collections: [], page_info: {} } if super_collection_data.nil?

      items = super_collection_data['items'] || {}
      collection_nodes = items['nodes'] || []

      favorite_movie_ids = Set.new
      favorite_tvshow_ids = Set.new

      if user_id.present?
        begin
          favorites_result = personalization.get_all_favorites(user_id)
          favorite_movie_ids = Set.new(favorites_result[:movies].map { |fav| fav[0] }) if favorites_result[:movies]
          favorite_tvshow_ids = Set.new(favorites_result[:tvshows].map { |fav| fav[0] }) if favorites_result[:tvshows]
        rescue => e
          Rails.logger.error "Failed to get favorites for user #{user_id}: #{e.message}"
        end
      end

      processed_collections = collection_nodes.map do |item|
        collection = item['collection']
        next if collection.nil?

        collection_items = collection['items'] || {}
        item_nodes = collection_items['nodes'] || []

        movies = []
        tvshows = []

        item_nodes.each do |node|
          if node['movie']
            movie = node['movie'].deep_dup
            movie['isFavorited'] = favorite_movie_ids.include?(movie['id'])
            movies << movie
          elsif node['tvshow']
            tvshow = node['tvshow'].deep_dup
            tvshow['isFavorited'] = favorite_tvshow_ids.include?(tvshow['id'])
            tvshows << tvshow
          end
        end

        {
          id: collection['id'],
          title: collection['title'],
          description: collection['description'],
          synopsis: collection['synopsis'],
          tags: collection['tags'],
          order_no: item['orderNo'],
          items: {
            movies: movies,
            tvshows: tvshows,
            all: movies + tvshows
          }
        }
      end.compact

      {
        super_collection: {
          id: super_collection_data['id'],
          title: super_collection_data['title'],
          description: super_collection_data['description']
        },
        collections: processed_collections,
        page_info: items['pageInfo'] || {}
      }
    end

    def process_collection_result(result)
      return { items: [], page_info: {} } if result.nil? || result[:collection].nil?

      collection = result[:collection]
      items_data = collection['items'] || {}
      item_nodes = items_data['nodes'] || []

      movies = []
      tvshows = []

      item_nodes.each do |node|
        if node['movie']
          movies << node['movie']
        elsif node['tvshow']
          tvshows << node['tvshow']
        end
      end

      {
        collection: {
          id: collection['id'],
          title: collection['title'],
          description: collection['description'],
          synopsis: collection['synopsis'],
          tags: collection['tags']
        },
        items: {
          movies: movies,
          tvshows: tvshows,
          all: movies + tvshows
        },
        page_info: items_data['pageInfo'] || {}
      }
    end

  end
end
