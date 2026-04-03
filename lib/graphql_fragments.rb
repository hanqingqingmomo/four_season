module Axinom
  module GraphqlFragments
    PAGE_INFO_FRAGMENT = <<~GQL
      fragment PageInfoFragment on PageInfo {
        endCursor
        hasNextPage
      }
    GQL

    BASE_FIELDS = <<~GQL.strip
      id
      title
      description
      synopsis
      cast
      releasedYear
      rating
    GQL

    GENRES_FRAGMENT_BODY = <<~GQL.strip
      genres {
        edges {
          node {
            genre {
              ...GenreFragment
            }
          }
        }
      }
    GQL

    GENRE_FRAGMENT = <<~GQL
      fragment GenreFragment on Genre {
        id
        title
        orderNo
      }
    GQL

    VIDEO_FIELDS = <<~GQL.strip
      nodes {
        audioLanguages
        captionLanguages
        dashManifest
        hlsManifest
        id
        isProtected
        lengthInSeconds
        outputFormat
        title
        type
        subtitleLanguages
      }
    GQL

    IMAGE_FIELDS = <<~GQL.strip
      nodes {
        path
        type
        width
      }
    GQL


    MOVIE_BASE_FRAGMENT = <<~GQL
      fragment MovieBaseFragment on Movie {
        #{BASE_FIELDS}
        length
        director
      }
    GQL

    MOVIE_VIDEOS_FRAGMENT = <<~GQL
      fragment MovieVideosFragment on Movie {
        videos {
          #{VIDEO_FIELDS}
        }
      }
    GQL

    MOVIE_GENRES_IDS_FRAGMENT = <<~GQL
      fragment MovieGenresIdsFragment on Movie {
        genres {
          edges {
            node {
              genreId
            }
          }
        }
      }
    GQL

    MOVIE_IMAGES_FRAGMENT = <<~GQL
      fragment MovieImagesFragment on Movie {
        images {
          #{IMAGE_FIELDS}
        }
      }
    GQL

    MOVIE_GENRES_FRAGMENT = <<~GQL
      fragment MovieGenresFragment on Movie {
        #{GENRES_FRAGMENT_BODY}
      }
    GQL

    TVSHOW_GENRES_FRAGMENT = <<~GQL
      fragment TvshowGenresFragment on Tvshow {
        #{GENRES_FRAGMENT_BODY}
      }
    GQL

    TVSHOW_BASE_FRAGMENT = <<~GQL
      fragment TvshowBaseFragment on Tvshow {
        #{BASE_FIELDS}
        directors
      }
    GQL

    TVSHOW_VIDEOS_FRAGMENT = <<~GQL
      fragment TvshowVideosFragment on Tvshow {
        videos {
          #{VIDEO_FIELDS}
        }
      }
    GQL

    TVSHOW_IMAGES_FRAGMENT = <<~GQL
      fragment TvshowImagesFragment on Tvshow {
        images {
          #{IMAGE_FIELDS}
        }
      }
    GQL


    SEASON_BASE_FRAGMENT = <<~GQL
      fragment SeasonBaseFragment on Season {
        id
        description
      }
    GQL

    EPISODE_BASE_FRAGMENT = <<~GQL
      fragment EpisodeBaseFragment on Episode {
        id
        description
        cast
        length
        originalTitle
        released
        title
        seasonId
        season {
          tvshowId
        }
      }
    GQL

    EPISODE_VIDEOS_FRAGMENT = <<~GQL
      fragment EpisodeVideosFragment on Episode {
        videos {
          #{VIDEO_FIELDS}
        }
      }
    GQL


    EPISODE_IMAGES_FRAGMENT = <<~GQL
      fragment EpisodeImagesFragment on Episode {
        images {
          #{IMAGE_FIELDS}
        }
      }
    GQL

    TVSHOW_SEASONS_FRAGMENT = <<~GQL
      fragment TvshowSeasonsFragment on Tvshow {
        seasons(orderBy: INDEX_ASC) {
          nodes {
            ...SeasonBaseFragment
            episodes {
              nodes {
                ...EpisodeBaseFragment
                ...EpisodeVideosFragment
                ...EpisodeImagesFragment
              }
            }
          }
        }
      }
    GQL


  end
end
