class AxinomCatalogService
  attr_reader :catalog, :collections, :personalization

  def initialize(opts = {})
    @catalog = Axinom::CatalogService.new(opts)
    @collections = Axinom::SuperCollectionService.new(opts)
    @personalization = Axinom::PersonalizationService.new(opts)

    @catalog.personalization = @personalization
    @personalization.catalog = @catalog
    @collections.personalization = @personalization
  end

  delegate :search, :get_all_genres, :get_movie_detail, :get_tv_detail,
           :get_movies, :get_episodes, :get_tvshows, :get_contents_by_genre,
           :get_movies_by_genre, :get_tvshows_by_genre, to: :catalog

  delegate :get_home_collection, :get_all_super_collections,
           :get_all_home_custom_query, :get_collection_by_id, to: :collections

  delegate :get_user_personalization_token, :set_personalization_key,
           :get_personalization_keys, :delete_personalization_key,
           :batch_set_personalization_keys, :set_user_preference,
           :get_user_preference, :add_to_favorites, :remove_from_favorites,
           :get_favorites, :add_to_watch_history, :get_watch_history,
           :get_favorites_list, :clear_watch_history, :get_all_favorites,
           :get_user_tvshow_contents, :get_user_movie_contents,
           :continue_watching, to: :personalization
end