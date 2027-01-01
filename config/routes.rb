Rails.application.routes.draw do
  # One address for the site. A login has to start where it finishes, on ideaboardz.com, or it is refused.
  # Pages already open on www keep working: their background requests are not redirected.
  constraints(lambda { |request| request.host == 'www.ideaboardz.com' && !request.xhr? }) do
    get '(*path)' => redirect(:host => 'ideaboardz.com'), :format => false
  end

  get '/' => 'retros#new'
  get 'retros/:retro_name/:retro_id/points.:format'=>'points#index_for_retro'

  get 'for/:name/:id(.:format)'=>'retros#show', :as => 'retro_for'
  patch 'for/:name/:id' => 'retros#update'
  get 'for/:board_name/:id/copy' => 'copies#new', :as => 'copy_board'
  post 'for/:board_name/:id/copy' => 'copies#create'
  get 'for/:name/:id/deleted' => 'deleted_points#index', :as => 'deleted_points'
  post 'for/:name/:id/deleted/:point_id/restore' => 'deleted_points#restore', :as => 'restore_deleted_point'
  delete 'for/:name/:id' => 'retros#destroy'
  put 'for/:name/:id/lock' => 'retros#lock', :as => 'board_lock'
  delete 'for/:name/:id/lock' => 'retros#unlock'
  get 'page/:name' => 'pages#show'

  get 'points/delete/:id.:format' =>'points#destroy'

  get 'retros/export/:id/:name.:format'=> 'retros#export', :as => 'export'

  resources :points

  # API Routes
  post 'api/retros(.:format)' => 'retros#create'
  get 'api/retros/:id/:name(.:format)' => 'retros#show'
  post 'api/retros/:retro_id/:retro_name/sections/:section_id/points(.:format)' => 'points#create'
  delete 'api/retros/:retro_id/:retro_name/sections/:section_id/points/:id(.:format)' => 'points#destroy'
  put 'api/retros/:retro_id/:retro_name/sections/:section_id/points/:id(.:format)' => 'points#update'
  post 'api/retros/:retro_id/:retro_name/sections/:section_id/points/:point_id/votes(.:format)' => 'votes#create'
  put 'api/retros/:retro_id/:retro_name/sections/:section_id/points/:point_id/done(.:format)' => 'checklists#tick'
  put 'api/retros/:retro_id/:retro_name/sections/:section_id/checklist(.:format)' => 'checklists#update'

  # A board is edited and deleted at its own address, above: an id alone must never lead to a board.
  resources :retros, :except => [:update, :destroy] do
    post 'remove_from_my_board', on: :member
  end
  get '/terms' => "site#tnc"
  get '/privacy' => 'site#privacy'
  # The page links its stylesheet and pictures through the asset pipeline, so it
  # gets their fingerprinted file names. A static file in public/ cannot.
  get '/developers' => 'site#developers', :defaults => {:format => 'html'}
  get "/auth/:provider/callback" => 'session#create'
  get "/auth/failure" => 'session#failure'
  get "/signin" => redirect('/')
  get "/signout" => 'session#destroy', :as => 'signout'
  get 'user/retros' => 'users#retros', :as => 'user_retros'
  root 'retros#new'
end
