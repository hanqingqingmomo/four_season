<script src="https://unpkg.com/swiper@8/swiper-bundle.min.js"></script>
<script>
    var base_url = 'https://web.bigmarker.com/mobile/api/v1';
    var page_url = new URL(window.location.href);
    const bmid = page_url.searchParams.get('bmid') || '';
    const routerId = page_url.searchParams.get('routerId') || ''
    const clientId = page_url.searchParams.get('clientId') || ''
    const series_id = 'e88fdf36468b';
    const header = {}
    $(document).ready(function () {
        // filter open
        $('.bigmarker-entertainment-filter-switch').on('click', function () {
            $('.bigmarker-entertainment-filter').toggle();
            if (!$('.bigmarker-entertainment-filter:visible').length) {
                $('.bigmarker-entertainment-filter-item').removeClass('onactive');
            }
        })
        // filter drop down
        $('.bigmarker-entertainment-filter-item').on('click', function (e) {
            const target_dom = e.target;
            if ($(target_dom).closest('.bigmarker-entertainment-filter-dropdown').length) {
                return;
            }
            $(this).toggleClass('onactive').siblings().removeClass('onactive');
        })
        $(document).on('click', function (e) {
            const target_dom = e.target;
            if ($(target_dom).closest('.bigmarker-entertainment-filter-item').length) {
                return;
            } else {
                $('.bigmarker-entertainment-filter-item').removeClass('onactive');
            }
        })
        // global variables
        var active_tab = 'all';
        let filter_list = []; // filter tag list
        var home_page_all_data; // all collections and films
        var marquee_data; // marquee data
        var continue_watching_list = []; // continue watching list
        var favorite_list = []; // favorite lists
        var show_favorite_list = []; // favorite list filter by category
        const active_map = {
            'tv-series': 'tvshows',
            'movies': 'movies',
            'favorites': 'favorites',
            'all': 'all',
        }
        // clear filter
        $('.js-clear-filter').on('click', function () {
            filter_list = [];
            $('.bigmarker-entertainment-checkbox').prop('checked', false).attr('checked', false);
            $('.js-filter-value').text('');
            $('.js-search-page').hide();
            $('.js-default-page').show();
            // clear result
            $('.bigmarker-search-result-list').empty();
            if (active_tab === 'favorites') {
                searchByCategory('FAVORITES');
            }
        })
        // filter change
        $(document).on('change', '.bigmarker-entertainment-checkbox', function () {
            filter_list = [];
            const parent = $(this).closest('.bigmarker-entertainment-filter-item');
            const text = $(this).data('title');
            parent.find('.js-filter-value').text(': ' + text);
            $('.bigmarker-entertainment-filter-item').each(function (index, ele) {
                const selected = $(ele).find('.bigmarker-entertainment-checkbox:checked');
                const id = selected.data('id');
                if (id) {
                    filter_list.push(id);
                }
            })
            $('.bigmarker-entertainment-filter-item').click();
            if (active_tab === 'tv-series') {
                $('.js-default-page').hide();
                $('.js-search-page').show();
                searchByCategory('TV_SHOW');
            } else if (active_tab === 'movies') {
                $('.js-default-page').hide();
                $('.js-search-page').show();
                searchByCategory('MOVIE');
            } else if (active_tab === 'favorites') {
                searchByCategory('FAVORITES')
            } else {
                $('.js-default-page').hide();
                $('.js-search-page').show();
                searchByCategory('');
            }
        })
        //  close filter
        $('.js-close-filter').on('click', function () {
            $('.bigmarker-entertainment-filter-switch').click();
        })
        // swiper
        var swiper

        function initSwiper() {
            swiper ? swiper.destroy() : '';
            swiper = new Swiper('.swiper', {
                observer: true,
                slidesPerView: '1.3',
                centeredSlides: true,
                loop: true,
                spaceBetween: 24,
                pagination: {
                    el: '.swiper-pagination',
                    clickable: true,
                },
                navigation: {
                    nextEl: '.swiper-button-next',
                    prevEl: '.swiper-button-prev',
                }
            });
        }
        initSwiper();
        function resizeSwiper() {
            if ($(window).width() <= 600) {
                swiper.params.slidesPerView = '1'
                swiper.updateSlides()
            } else {
                swiper.params.slidesPerView = '1.3'
                swiper.updateSlides()
            }
        }

        resizeSwiper();
        $(window).on('resize', function () {
            resizeSwiper();
        })
        // scroll box
        // distance = item width + gap
        const distance = 182 + 42;

        function scrollByDistance(scrollBox, _distance) {
            const currentPosition = scrollBox.scrollLeft;
            scrollBox.scrollTo({
                left: currentPosition + _distance,
                behavior: 'smooth'
            });
        }

        $(document).on('click', '.js-film-prev', function () {
            const film_list = $(this).siblings('.bigmarker-channel-film-list');
            scrollByDistance(film_list[0], -distance);
        })
        $(document).on('click', '.js-film-next', function () {
            const film_list = $(this).siblings('.bigmarker-channel-film-list');
            scrollByDistance(film_list[0], distance);
        })

        // button
        function visibilityAdjust(_this) {
            const scrollBox = _this.get(0);
            const prev_button = _this.siblings('.js-film-prev');
            const next_button = _this.siblings('.js-film-next');
            if (scrollBox.scrollLeft <= 1) {
                // max left
                prev_button.hide();
            } else {
                prev_button.show();
            }
            if (scrollBox.scrollWidth - scrollBox.scrollLeft <= scrollBox.clientWidth) {
                next_button.hide();
            } else {
                next_button.show();
            }
        }

        $('.bigmarker-channel-film-list').on('scroll', function () {
            visibilityAdjust($(this))
        })

        // if box overflow
        function judgeScroll() {
            $('.bigmarker-channel-film-list').each(function (index, ele) {
                if (ele.scrollWidth > ele.clientWidth) {
                    visibilityAdjust($(this))
                } else {
                    const prev_button = $(this).siblings('.js-film-prev');
                    const next_button = $(this).siblings('.js-film-next');
                    prev_button.hide();
                    next_button.hide();
                }
            })
        }

        $(window).on('resize', function () {
            judgeScroll();
        })
        // tab change
        $('.bigmarker-entertainment-tab-item').on('click', function () {
            const cate = $(this).data('cate');
            active_tab = cate;
            const before_item = $('.bigmarker-entertainment-tab-item.onactive');
            const cate_before = before_item.data('cate');
            if (cate === cate_before) {
                return
            }
            $(this).addClass('onactive').siblings().removeClass('onactive');
            if (cate === 'tv-series') {
                renderAfterGetData('tvshows');
                renderMarqueeAfterGetData('tvshows');
                searchByCategory('TV_SHOW');
                renderTypeListContinue('tvshows');
            } else if (cate === 'movies') {
                renderAfterGetData('movies');
                renderMarqueeAfterGetData('movies');
                searchByCategory('MOVIE');
                renderTypeListContinue('movies');
            } else if (cate === 'favorites') {
                renderFavorites();
                searchByCategory('FAVORITES', true);
                renderTypeListContinue('');
                // $('.js-clear-filter').click();
                // if ($('.bigmarker-entertainment-filter:visible').length) {
                //     $('.js-close-filter').click();
                // }
            } else {
                renderAfterGetData('all');
                renderMarqueeAfterGetData('all');
                searchByCategory('');
                renderTypeListContinue('all');
            }
            window.scrollTo({
                top: 0,
                behavior: "smooth"
            })
        })
        // search

        function createMovieItem(movie) {
            const id = movie.id;
            const images = movie.images || {};
            const nodes = images.nodes || [];
            const poster = nodes.find(item => item.type === 'POSTER') || {};
            const hero_img = nodes.find(item => item.type === 'HERO_STILL') || {}
            let url = poster.path || "";
            let url_hero = hero_img.path || "";
            if (url.indexOf('/transform') === 0) {
                url = 'https://image.service.eu.axinom.net' + url;
            }
            // link_to_series_9d2bd8a777db  tv
            // link_to_series_0de96295c964 movie
            const link_to_page = id.indexOf('tvshow') > -1 ? "{{ link_to_series_9d2bd8a777db }}" : "{{ link_to_series_0de96295c964 }}"
            const item = `
          <a href="${link_to_page}?type=go_video_detail&movie_id=${id}&poster=${url_hero}&bmid=${bmid}" class="bigmarker-film-item">
            <div class="bigmarker-film-img">
              <img src="${url}" alt="${movie.title}">
            </div>
            <div class="bigmarker-film-info">
              <div class="bigmarker-film-name">${movie.title}</div>
              <div class="bigmarker-film-year">${movie.releasedYear}</div>
            </div>
          </a>`
            return item;
        }
        function createContinueItemMovie(movie) {
            const id = movie.id;
            const images = movie.images || {};
            const nodes = images.nodes || [];
            const poster = nodes.find(item => item.type === 'POSTER') || {};
            const hero_img = nodes.find(item => item.type === 'HERO_STILL') || {}
            let url = poster.path || "";
            let url_hero = hero_img.path || "";
            if (url.indexOf('/transform') === 0) {
                url = 'https://image.service.eu.axinom.net' + url;
            }
            const link_to_page =  "{{ link_to_series_0de96295c964 }}"
            let href = link_to_page + `?type=go_video_detail&movie_id=${id}&poster=${url_hero}&bmid=${bmid}`;
            const left_seconds = movie.duration_seconds - movie.position_seconds;
            const left_hours = Math.floor(left_seconds / 3600);
            const left_minutes = Math.floor(left_seconds % 3600 / 60);
            const item = `
          <a href="${href}" class="bigmarker-film-item">
            <div class="bigmarker-film-img">
            <div class="bigmarker-film-history-mask">
                <div class="bigmarker-viewing-history-total">
                  <div class="bigmarker-viewing-history-left" style="width: ${100 - movie.progress_percentage}%;"></div>
                </div>
                <div class="bigmarker-movie-left-time">
                  <span>${left_hours >= 10 ? left_hours : '0' + left_hours} hr</span>
                  <span>${left_minutes >= 10 ? left_minutes : '0' + left_minutes} min</span>
                  <span>Left</span>
                </div>
              </div>
              <img src="${url}" alt="${movie.title}">
            </div>
            <div class="bigmarker-film-info">
              <div class="bigmarker-film-name">${movie.title}</div>
              <div class="bigmarker-film-year">${movie.releasedYear || movie.released || ''}</div>
            </div>
          </a>`
            return item;
        }
        function createContinueItemTv(episode_map) {
            const id_map = episode_map.season || {};
            const movie = id_map.tvshow || {};
            const id = movie.id;
            const images = movie.images || {};
            const nodes = images.nodes || [];
            const poster = nodes.find(item => item.type === 'POSTER') || {};
            const hero_img = nodes.find(item => item.type === 'HERO_STILL') || {}
            let url = poster.path || "";
            let url_hero = hero_img.path || "";
            if (url.indexOf('/transform') === 0) {
                url = 'https://image.service.eu.axinom.net' + url;
            }
            const link_to_page = "{{ link_to_series_9d2bd8a777db }}";
            let href = link_to_page + `?type=go_video_detail&movie_id=${id}&poster=${url_hero}&bmid=${bmid}&season_id=${episode_map.seasonId}&episode_id=${episode_map.id}`;
            const left_seconds = episode_map.duration_seconds - episode_map.position_seconds;
            const left_hours = Math.floor(left_seconds / 3600);
            const left_minutes = Math.floor(left_seconds % 3600 / 60);
            const item = `
          <a href="${href}" class="bigmarker-film-item">
            <div class="bigmarker-film-img">
            <div class="bigmarker-film-history-mask">
                <div class="bigmarker-viewing-history-total">
                  <div class="bigmarker-viewing-history-left" style="width: ${100 - episode_map.progress_percentage}%;"></div>
                </div>
                <div class="bigmarker-movie-left-time">
                  <span>${left_hours >= 10 ? left_hours : '0' + left_hours} hr</span>
                  <span>${left_minutes >= 10 ? left_minutes : '0' + left_minutes} min</span>
                  <span>Left</span>
                </div>
              </div>
              <img src="${url}" alt="${movie.title}">
            </div>
            <div class="bigmarker-film-info">
              <div class="bigmarker-film-name">${movie.title}</div>
              <div class="bigmarker-film-year">${movie.releasedYear}</div>
            </div>
          </a>`
            return item;
        }
        function createContinueItem(movie) {
            const type = movie.content_type;
            if (type === 'movie') {
                return createContinueItemMovie(movie);
            } else {
                return createContinueItemTv(movie);
            }
        }

        // abandoned _getData
        function _getData(obj) {
            return;
            const url = obj.url;
            $.ajax({
                url: url,
                type: 'GET',
                dataType: 'json',
                success: function (data) {
                    const movies = data.list || [];
                    // js-list-trending
                    $('.js-list-trending .bigmarker-channel-film-list').empty()
                    movies.forEach(function (item) {
                        const movie = createMovieItem(item);
                        $('.js-list-trending .bigmarker-channel-film-list').append($(movie));
                    })
                    judgeScroll();
                },
            });
        }

        // abandoned function
        _getData({
            url: `${base_url}/tcs_travels/movies?bmid=${bmid}&series_id=${series_id}`
        });

        function loading(flag) {
            if (flag) {
                $('.js-loading').css({
                    display: 'flex'
                })
            } else {
                $('.js-loading').hide()
            }
            // document.body.style.overflow = flag ? 'hidden' : 'auto';
        }
        function renderMarqueeAfterGetData(type) {
            renderSwiper(marquee_data['collections'], type);
        }
        function renderAfterGetData(type) {
            renderTypeList({
                list: home_page_all_data["collections"] || [],
                list_type: type
            })
            loading(false);
            judgeScroll();
        }
        // get marquee data
        function getMarquee(type, only_update_data){
            $.ajax({
                url: `${base_url}/tcs_travels/home_collection?bmid=${bmid}&collection_id=collection-43&series_id=${series_id}`,
                type: 'GET',
                dataType: 'json',
                success: function (data) {
                    marquee_data = data;
                    renderMarqueeAfterGetData(type);
                    if (!only_update_data) {
                    }
                },
                complete: function () {
                }
            });
        }
        // all tab data
        function getData(type) {
            if ($('.js-search-page:visible').length) {
                //
            } else {
                loading(true);
            }
            $.ajax({
                url: `${base_url}/tcs_travels/home_collection?bmid=${bmid}&series_id=${series_id}`,
                type: 'GET',
                dataType: 'json',
                success: function (data) {
                    home_page_all_data = data;
                    renderAfterGetData(type);
                },
                complete: function () {
                }
            });
        }
        // function render favorites
        function renderFavorites(show_skeleton) {
            if (show_skeleton) {
                renderTypeListFavorite([], show_skeleton);
            } else {
                renderTypeListFavorite(favorite_list);
                searchItem();
                $('.bigmarker-entertainment-swiper').hide();
                judgeScroll();
            }
        }
        // favorites tab
        function getDataFavorites(data='', cb) {
            // loading(true);
            $.ajax({
                url: `${base_url}/tcs_travels/favorites?bmid=${bmid}&genre_ids=${data}&series_id=${series_id}`,
                type: 'GET',
                dataType: 'json',
                success: function (data) {
                    const _data = data.data || {};
                    favorite_list = _data.nodes || [];
                    if (cb) {
                        cb();
                    }
                },
                complete: function () {
                }
            });
        }

        // render swiper
        function renderSwiper(data, type) {
            // all movies tvshows
            const marquee = data.find(item => item.title === 'Marquee') || {};
            const items_map = marquee.items || {};
            const list = items_map[type] || []
            $('.swiper-wrapper').empty();
            list.forEach(function (movie) {
                const id = movie.id;
                const images = movie.images || {};
                const nodes = images.nodes || [];
                const hero_img = nodes.find(item => item.type === 'HERO_STILL') || {}
                let url_hero = hero_img.path || "";
                const link_to_page = id.indexOf('tvshow') > -1 ? "{{ link_to_series_9d2bd8a777db }}" : "{{ link_to_series_0de96295c964 }}"
                const slide = `
            <div class="swiper-slide">
          <div class="bigmarker-entertainment-swiper-item">
            <div class="bigmarker-swiper-movie">
              <div class="bigmarker-swiper-movie-info">
                <p class="bigmarker-swiper-movie-type">FEATURED FILM of the Month</p>
                <h1 class="bigmarker-swiper-movie-title">${movie.title}</h1>
              </div>
              <div class="bigmarker-swiper-movie-operation">
                <a href="${link_to_page}?type=go_video_detail&movie_id=${id}&poster=${url_hero}&bmid=${bmid}" class="bigmarker-swiper-movie-watch">
                  <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none">
                    <rect x="0.25" y="0.25" width="23.5" height="23.5" rx="11.75" fill="white"/>
                    <rect x="0.25" y="0.25" width="23.5" height="23.5" rx="11.75" stroke="black" stroke-width="0.5"/>
                    <path d="M16 12L10 16L10 8L16 12Z" fill="black"/>
                  </svg>
                  <span>Watch</span>
                </a>
                <a data-id="${movie.id}" class="bigmarker-swiper-add-favorite js-add-favorite ${movie.isFavorited ? 'added' : ''}" href="javascript:;">
                  <span class="not-add-favorite">Add to Favorites</span>
                  <svg class="not-add-favorite" xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16" fill="none">
                    <path d="M8 2C11.3 2 14 4.7 14 8C14 11.3 11.3 14 8 14C4.7 14 2 11.3 2 8C2 4.7 4.7 2 8 2ZM8 1C4.15 1 1 4.15 1 8C1 11.85 4.15 15 8 15C11.85 15 15 11.85 15 8C15 4.15 11.85 1 8 1Z" fill="#FEFEFC"></path>
                    <path d="M12 7.5H8.5V4H7.5V7.5H4V8.5H7.5V12H8.5V8.5H12V7.5Z" fill="#FEFEFC"></path>
                  </svg>
                  <span class="added-favorite">Remove from Favorites</span>
                  <svg class="added-favorite" xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16" fill="none">
                    <path d="M8 2C11.3 2 14 4.7 14 8C14 11.3 11.3 14 8 14C4.7 14 2 11.3 2 8C2 4.7 4.7 2 8 2ZM8 1C4.15 1 1 4.15 1 8C1 11.85 4.15 15 8 15C11.85 15 15 11.85 15 8C15 4.15 11.85 1 8 1Z" fill="#FEFEFC"></path>
                    <path d="M12 7.5H8.5H7.5H4V8.5H7.5H8.5H12V7.5Z" fill="#FEFEFC"></path>
                  </svg>
                </a>
              </div>
            </div>
            <img src="${url_hero}" alt="">
          </div>
        </div>`
                $('.swiper-wrapper').append(slide);
            })
            $('.bigmarker-entertainment-swiper').show();
            initSwiper();
        }
        // swiper add to favorites
        const add_to_favorite = debounce(function(id, flag, that) {
            $.ajax({
                url: `${base_url}/tcs_travels/` + (flag ? 'remove_favorite' : 'favorite'),
                type: 'POST',
                data: {
                    content_type: id.indexOf('movie') > -1 ? 'movie' : 'tvshow',
                    content_id: id,
                    bmid: `${bmid}`,
                    series_id: series_id
                },
                dataType: 'json',
                success: function (data) {
                    if (data === 1) {
                        if (flag) {
                            that.removeClass('added')
                        } else {
                            that.addClass('added');
                        }
                    }
                },
                complete: function() {
                    const type = active_map[active_tab];
                    getMarquee(type, true);
                }
            });
        }, 1000)
        $(document).on('click', '.js-add-favorite',function() {
            const flag = $(this).hasClass('added');
            const that = $(this);
            if (flag) {
                that.removeClass('added')
            } else {
                that.addClass('added');
            }
            const id = $(this).attr('data-id');
            add_to_favorite(id, flag, that);
        })

        // render type list(like marquee、just landed and so on)
        function renderTypeList(obj) {
            // all type list
            const type_list = obj.list || [];
            const type = obj["list_type"] || 'all'
            // each type film list
            let last_title = 'All Movies & TV';
            if (type === 'movies') {
                last_title = 'All Movies';
            } else if(type === 'tvshows') {
                last_title = 'All Tv';
            } else {
                last_title = 'All Movies & TV'
            }
            $('.bigmarker-film-channel-container').children().not(".js-viewing-history").remove();
            type_list.forEach(function (item, index) {
                const item_list = item.items[type] || [];
                const film_channel_class = item.title ? 'js-list-' + item.title.toLowerCase() : '';
                let film_channel_item_start = `
            <div class="bigmarker-film-channel-item ${film_channel_class}">
      <h3 class="bigmarker-film-channel-title film-row-padding">${item.title === 'All Movies & TV' ? last_title : item.title}</h3>
      <div class="bigmarker-film-list-container">
        <div class="bigmarker-channel-film-list-button js-film-prev" style="display: none;">
          <svg xmlns="http://www.w3.org/2000/svg" width="13" height="23" viewBox="0 0 13 23" fill="none">
            <path d="M1.5 11.5L0.792893 12.2071C0.402369 11.8166 0.402369 11.1834 0.792893 10.7929L1.5 11.5ZM12.2071 20.7929L12.9142 21.5L11.5 22.9142L10.7929 22.2071L11.5 21.5L12.2071 20.7929ZM11.5 1.5L12.2071 2.20711L2.20711 12.2071L1.5 11.5L0.792893 10.7929L10.7929 0.792892L11.5 1.5ZM1.5 11.5L2.20711 10.7929L12.2071 20.7929L11.5 21.5L10.7929 22.2071L0.792893 12.2071L1.5 11.5Z" fill="#FEFEFC"></path>
          </svg>
        </div>
        <div class="bigmarker-channel-film-list-button js-film-next">
          <svg xmlns="http://www.w3.org/2000/svg" width="13" height="23" viewBox="0 0 13 23" fill="none">
            <path d="M1.5 11.5L0.792893 12.2071C0.402369 11.8166 0.402369 11.1834 0.792893 10.7929L1.5 11.5ZM12.2071 20.7929L12.9142 21.5L11.5 22.9142L10.7929 22.2071L11.5 21.5L12.2071 20.7929ZM11.5 1.5L12.2071 2.20711L2.20711 12.2071L1.5 11.5L0.792893 10.7929L10.7929 0.792892L11.5 1.5ZM1.5 11.5L2.20711 10.7929L12.2071 20.7929L11.5 21.5L10.7929 22.2071L0.792893 12.2071L1.5 11.5Z" fill="#FEFEFC"></path>
          </svg>
        </div>
        <div class="bigmarker-channel-film-list">`;
                item_list.forEach(function (item) {
                    const movie = createMovieItem(item);
                    film_channel_item_start += movie;
                })
                const film_channel_item_end = `
        </div>
      </div>
    </div>`
                const film_channel_item = film_channel_item_start + film_channel_item_end;

                $('.bigmarker-film-channel-container').append(film_channel_item);
            })
        }

        function skeletonDom() {
            return `<div class="bigmarker-film-channel-item">
  <div class="bigmarker-film-list-container">
    <div class="bigmarker-channel-film-list bigmarker-favorite-list">
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
      <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>
    </div>
  </div>
</div>`
        }

        // render type list(favorites)
        function renderTypeListFavorite(list, show_skeleton) {
            $('.bigmarker-film-channel-container').children().not(".js-viewing-history").remove();
            if (show_skeleton) {
                $('.bigmarker-film-channel-container').append(skeletonDom());
            } else {
                const film_channel_class = 'js-list-favorites';
                let film_channel_item_start = `
            <div class="bigmarker-film-channel-item ${film_channel_class}">
      <div class="bigmarker-film-list-container">
<div class="bigmarker-favorite-empty">
<div class="bigmarker-favorite-empty-icon">
<svg xmlns="http://www.w3.org/2000/svg" width="30" height="27" viewBox="0 0 30 27" fill="none">
  <path d="M15 6.02667C15.3011 6.02667 15.5472 5.93056 15.7383 5.73833C15.9306 5.54722 16.0267 5.30111 16.0267 5C16.0267 4.69889 15.9306 4.45278 15.7383 4.26167C15.5461 4.07056 15.3 3.975 15 3.975C14.7 3.975 14.4539 4.07056 14.2617 4.26167C14.0694 4.45278 13.9733 4.69889 13.9733 5C13.9733 5.30111 14.0694 5.54722 14.2617 5.73833C14.4539 5.92944 14.7 6.02556 15 6.02667ZM15 19.0383C15.2378 19.0383 15.4361 18.9589 15.595 18.8C15.7539 18.6411 15.8333 18.4428 15.8333 18.205V9.74333C15.8333 9.50667 15.7539 9.30889 15.595 9.15C15.4361 8.99111 15.2378 8.91111 15 8.91C14.7622 8.90889 14.5639 8.98889 14.405 9.15C14.2461 9.31111 14.1667 9.50889 14.1667 9.74333V18.205C14.1667 18.4428 14.2461 18.6411 14.405 18.8C14.5639 18.9589 14.7622 19.0383 15 19.0383ZM5.12833 23.3333L2.28833 26.1733C1.86722 26.5944 1.38056 26.6911 0.828333 26.4633C0.276111 26.2356 0 25.8217 0 25.2217V2.69333C0 1.92556 0.257222 1.285 0.771667 0.771667C1.28611 0.258333 1.92667 0.00111111 2.69333 0H27.3083C28.075 0 28.7156 0.257222 29.23 0.771667C29.7444 1.28611 30.0011 1.92667 30 2.69333V20.6417C30 21.4083 29.7433 22.0489 29.23 22.5633C28.7167 23.0778 28.0761 23.3344 27.3083 23.3333H5.12833ZM4.41667 21.6667H27.3083C27.5639 21.6667 27.7989 21.56 28.0133 21.3467C28.2278 21.1333 28.3344 20.8983 28.3333 20.6417V2.69167C28.3333 2.43611 28.2267 2.20111 28.0133 1.98667C27.8 1.77222 27.565 1.66556 27.3083 1.66667H2.69167C2.43611 1.66667 2.20111 1.77333 1.98667 1.98667C1.77222 2.2 1.66556 2.435 1.66667 2.69167V24.4083L4.41667 21.6667Z" fill="white"/>
</svg>
</div>
<div class="bigmarker-favorite-empty-text">
<p>Looks like you haven’t favorited</p>
<p>anything yet</p>
</div>
</div>
        <div class="bigmarker-channel-film-list bigmarker-favorite-list">`;
                list.forEach(function (item) {
                    const movie = createMovieItem(item);
                    film_channel_item_start += movie;
                })
                const film_channel_item_end = `
        </div>
      </div>
    </div>`
                const film_channel_item = film_channel_item_start + film_channel_item_end;
                $('.bigmarker-film-channel-container').append(film_channel_item);
            }
        }

        // render type list(continue watching)
        function renderTypeListContinue(type) {
            let new_list = [];
            if (type === 'all') {
                new_list = continue_watching_list.filter(() => true);
            } else if (type === 'movies') {
                new_list = continue_watching_list.filter(function(item) {
                    return item.content_type === 'movie'
                })
            } else if (type === 'tvshows') {
                new_list = continue_watching_list.filter(function(item) {
                    return item.content_type === 'episode'
                })
            }
            $('.js-viewing-history .bigmarker-channel-film-list').empty();
            if (!new_list.length) {
                $('.js-viewing-history').addClass('hide');
            } else {
                $('.js-viewing-history').removeClass('hide');
            }
            new_list.forEach(function(item) {
                const continue_watching_item = createContinueItem(item);
                $('.js-viewing-history .bigmarker-channel-film-list').append(continue_watching_item)
            });
            judgeScroll();
        }

        // create category item
        function createCategoryItem(data, type) {
            const item = `<div class="bigmarker-entertainment-drop-filter-item">
                  <input class="bigmarker-entertainment-checkbox" data-id="${data.id}" data-title="${data.title}" name="${type}" id="${data.id}" type="radio">
                  <label class="bigmarker-entertainment-label" for="${data.id}">${data.title}</label>
                </div>`
            return item;
        }

        // get all categories
        function getCategories() {
            $.ajax({
                url: `${base_url}/tcs_travels/genres?bmid=${bmid}&series_id=${series_id}`,
                type: 'GET',
                dataType: 'json',
                success: function (data) {
                    $('.bigmarker-entertainment-filter-item[data-id="genres"] .bigmarker-entertainment-drop-list').empty();
                    const _data = data.data || {};
                    const list = _data.nodes || [];
                    list.forEach(function (item) {
                        const ca_item = createCategoryItem(item, "genres");
                        $('.bigmarker-entertainment-filter-item[data-id="genres"] .bigmarker-entertainment-drop-list').append(ca_item)
                    })
                },
            });
        }
        // get continue watching
        function getContinueWatching() {
            $.ajax({
                url: `${base_url}/tcs_travels/continue_watching?bmid=${bmid}&series_id=${series_id}`,
                type: 'GET',
                dataType: 'json',
                success: function (data) {
                    const data_map = data.data || {};
                    continue_watching_list = data_map.nodes || [];
                    renderTypeListContinue('all');
                },
                complete: function () {
                }
            });
        }
        // init
        function init() {
            getMarquee('all');
            getData('all');
            getCategories();
            getContinueWatching();
            getDataFavorites();
        }
        init();

        // back from detail
        function backFromDetail() {
            if (active_tab === 'favorites') {
                searchByCategory('FAVORITES');
            }
        }
        window['back_from_detail'] = backFromDetail;

        // search
        function debounce(func, wait) {
            let timeout;
            return function executedFunction(...args) {
                const later = () => {
                    clearTimeout(timeout);
                    func(...args);
                };
                clearTimeout(timeout);
                timeout = setTimeout(later, wait);
            };
        }

        const doSearch = () => {
            searchItem();
        };

        const debouncedSearch = debounce(doSearch, 500);
        $('.bigmarker-entertainment-search-input').on('input', (event) => {
            debouncedSearch(event.target.value);
        }).on('change', function() {
            searchItem();
        }).on('blur', function() {
            searchItem();
        }).on('keyup', function() {
            if (e.keyCode === 13) {
                searchItem();
            }
        })
        // search by keyword
        function searchItem() {
            const keyword = $('.bigmarker-entertainment-search-input').val().trim() || '';
            $('.bigmarker-film-item').each(function(index, ele) {
                $(ele).css('display', 'flex');
                const title = $(ele).find('.bigmarker-film-name').text() || '';
                if (title.indexOf(keyword) > -1) {
                    $(ele).css('display', 'flex')
                } else {
                    $(ele).hide();
                }
            })
        }
        // render search loading skeleton
        function renderSearchSkeleton() {
            $(`.bigmarker-search-result-item .bigmarker-search-result-list`).empty();
            $('.bigmarker-search-result-item').each(function(index, ele) {
                const list = $(ele).find('.bigmarker-search-result-list');
                const item = ` <div class="bigmarker-film-item" style="gap: 16px;">
        <div class="bigmarker-film-img">
          <div class="skeleton" style="width: 100%; aspect-ratio: 91 / 135;"></div>
        </div>
        <div class="bigmarker-film-info" style="align-items: flex-start;">
          <div class="skeleton text-line" style="width: 159px;"></div>
          <div class="skeleton text-line" style="width: 97px"></div>
        </div>
      </div>`;
                for(var i = 0; i <= 2; i++) {
                    list.append(item)
                }
            })
        }
        // search by category
        function searchByCategory(type, hide_loading) {
            if (filter_list.length) {
                $('.js-default-page').hide();
                $('.js-search-page').show();
            }
            const categories = filter_list.join(',');
            if ($('.js-search-page:visible').length) {
                loading(true);
            }
            let url;
            if (type === 'FAVORITES') {
                loading(true);
                $('.js-search-page').hide();
                $('.js-default-page').show();
                renderFavorites(true);
                getDataFavorites(categories, function() {
                    loading(false);
                    renderFavorites();
                })
            } else {
                renderSearchSkeleton();
                url = `${base_url}/tcs_travels/search?bmid=${bmid}&genre_ids=${categories}&relation_type=${type || ''}&series_id=${series_id}`;
                $.ajax({
                    url: url,
                    type: 'GET',
                    dataType: 'json',
                    success: function (data) {
                        const _data = data.data || {};
                        const word_map = _data.node || {};
                        Object.keys(word_map).forEach(function(item) {
                            const list = word_map[item] || [];
                            $(`.js-result-list-${item === '#' ? "special" : item} .bigmarker-search-result-list`).empty();
                            list.forEach(function(movie) {
                                const movie_item = createMovieItem(movie);
                                $(`.js-result-list-${item === '#' ? "special" : item} .bigmarker-search-result-list`).append(movie_item)
                            })
                        })
                        searchItem();
                        if ($('.js-search-page:visible').length) {
                            loading(false);
                        }
                    },
                    complete: function() {
                    }
                });
            }

        }

    })
</script>