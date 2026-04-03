require 'sinatra'
require 'json'
require 'httparty'


Dir[File.join(__dir__, 'lib', '*.rb')].each { |file| require_relative file }

set :port, ENV.fetch('PORT', 3000).to_i
set :bind, '0.0.0.0'
set :public_folder, File.join(__dir__, 'public')
set :views, File.join(__dir__, 'views')


HTML_TEMPLATE = File.read(File.join(settings.views, 'h.html'))


def axinom_opts
  { rid: params['routerId'], cid: params['clientId'] }.compact
end


get '/series/:series_id/landing_page' do
  series_id = params[:series_id]
  bmid = params[:bmid]

  halt 400, 'Missing bmid parameter' unless bmid

  html = HTML_TEMPLATE.dup

  html.gsub!("base_url = 'https://web.bigmarker.com/mobile/api/v1'", "base_url = ''")
  html.gsub!("{{webinar_id}}", series_id)
  html.gsub!("{{template_css}}", "")
  html.gsub!("{{template_js}}", "")

  html.gsub!("{{bigmarker_helper_js}}", '<script src="https://code.jquery.com/jquery-3.6.0.min.js"></script>')

  html.gsub!("{{ link_to_series_9d2bd8a777db }}", "/details/tvshow")
  html.gsub!("{{ link_to_series_0de96295c964 }}", "/details/movie")

  content_type :html
  html
end


before '/mobile/api/v1/*' do
  content_type :json
end


get '/mobile/api/v1/tcs_travels/home_collection' do
  bmid = params[:bmid]
  collection_id = params[:collection_id]
  exclude_id = params[:exclude_collection_id]
  per_page = (params[:per_page] || 20).to_i
  cursor = params[:cursor]

  catalog = AxinomCatalogService.new(axinom_opts)
  result = catalog.get_home_collection(
    key: Axinom::SuperCollectionService::ALL_HOME,
    per_page: per_page,
    cursor: cursor,
    user_id: bmid,
    collection_id: collection_id,
    exclude_collection_id: exclude_id
  )
  result.to_json
end

get '/mobile/api/v1/tcs_travels/favorites' do
  bmid = params[:bmid]
  genre_ids = params[:genre_ids]
  genre_id = genre_ids&.split(',')&.first

  catalog = AxinomCatalogService.new(axinom_opts)
  result = catalog.get_favorites_list(bmid, genre_id)
  result.to_json
end

get '/mobile/api/v1/tcs_travels/search' do
  bmid = params[:bmid]
  genre_ids = params[:genre_ids]
  relation_type = params[:relation_type]
  genre_id = genre_ids&.split(',')&.first

  catalog = AxinomCatalogService.new(axinom_opts)

  case relation_type
  when 'MOVIE'
    res = catalog.get_movies_by_genre(genre_id, per_page: nil, cursor: nil)
    organized = res[:organized_by_alphabet] || {}
    { data: { node: organized } }.to_json
  when 'TV_SHOW'
    res = catalog.get_tvshows_by_genre(genre_id, per_page: nil, cursor: nil)
    organized = res[:organized_by_alphabet] || {}
    { data: { node: organized } }.to_json
  else # all
    movies_res = catalog.get_movies_by_genre(genre_id, per_page: nil, cursor: nil)
    tvshows_res = catalog.get_tvshows_by_genre(genre_id, per_page: nil, cursor: nil)
    combined = (movies_res[:list] || []) + (tvshows_res[:list] || [])
    organized = {}
    ('A'..'Z').each { |l| organized[l] = [] }
    organized['#'] = []
    organized['0-9'] = []
    combined.each do |item|
      title = item['title'].to_s
      first_char = title[0]&.upcase
      if ('0'..'9').include?(first_char)
        organized['0-9'] << item
      elsif ('A'..'Z').include?(first_char)
        organized[first_char] << item
      else
        organized['#'] << item
      end
    end
    organized.each { |_k, v| v.sort_by! { |i| i['title'].to_s.downcase } }
    { data: { node: organized } }.to_json
  end
end


get '/mobile/api/v1/tcs_travels/genres' do
  catalog = AxinomCatalogService.new(axinom_opts)
  catalog.get_all_genres.to_json
end

get '/mobile/api/v1/tcs_travels/continue_watching' do
  bmid = params[:bmid]
  catalog = AxinomCatalogService.new(axinom_opts)
  catalog.continue_watching(bmid).to_json
end


post '/mobile/api/v1/tcs_travels/favorite' do
  bmid = params[:bmid]
  content_type = params[:content_type]
  content_id = params[:content_id]
  catalog = AxinomCatalogService.new(axinom_opts)
  catalog.add_to_favorites(bmid, content_type, content_id)
  '1'
end


post '/mobile/api/v1/tcs_travels/remove_favorite' do
  bmid = params[:bmid]
  content_type = params[:content_type]
  content_id = params[:content_id]
  catalog = AxinomCatalogService.new(axinom_opts)
  catalog.remove_from_favorites(bmid, content_type, content_id)
  '1'
end


get '/details/:type/:id' do
  "Detail page for #{params[:type]} #{params[:id]} - not implemented yet"
end

puts "Starting Sinatra server on http://0.0.0.0:#{settings.port}"
puts "Example: http://127.0.0.1:#{settings.port}/series/tcs-entertainment/landing_page?bmid=YOUR_BMID"