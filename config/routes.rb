Rails.application.routes.draw do
  # Redirect to localhost from 127.0.0.1 to use same IP address with Vite server
  constraints(host: "127.0.0.1") do
    get "(*path)", to: redirect { |params, req| "#{req.protocol}localhost:#{req.port}/#{params[:path]}" }
  end
  root "home#index"
  resources :warehouses, only: %i[index new create edit update destroy]
  resources :products, only: %i[index new create edit update destroy]
  resources :locations, only: %i[index new create edit update destroy]
  get "shelves/qr_labels", to: "shelves#qr_labels", as: :shelf_qr_labels
  resources :shelves, only: %i[index new create edit update destroy]
  resources :stocks, only: %i[index new create edit update destroy]
  resources :shipments, only: %i[index]
  resources :batch_runs, only: %i[index show]
  resources :webhooks, only: %i[index show new create edit update destroy] do
    member do
      post :regenerate_secret
    end
  end
  get "allocations", to: "allocation_list#index", as: :allocations
  post "allocations/bulk", to: "allocation_list#bulk_allocate", as: :bulk_allocate_allocations
  post "allocations/:id/allocate", to: "allocation_list#allocate", as: :allocate_allocation
  post "allocations/:id/release", to: "allocation_list#release", as: :release_allocation
  get "packings", to: "packing_list#index", as: :packings
  post "packings/bulk", to: "packing_list#bulk_pack", as: :bulk_pack_packings
  post "packings/:id/pack", to: "packing_list#pack", as: :pack_packing
  post "packings/:id/unpack", to: "packing_list#unpack", as: :unpack_packing
  get "slip_exports", to: "slip_exports#index", as: :slip_exports
  post "slip_exports/bulk", to: "slip_exports#bulk_export", as: :bulk_export_slip_exports
  post "slip_exports/:id/export", to: "slip_exports#export", as: :export_slip_export
  # 伝票・検品・出庫は箱（伝票）単位
  resources :shipment_boxes, only: [] do
    member do
      get :delivery_slip, to: "delivery_slips#show"
      get "delivery_slip/pdf", to: "delivery_slips#pdf", as: :delivery_slip_pdf
      get :inspection, to: "inspections#show"
      post "inspection/check", to: "inspections#check", as: :inspection_check
      post "inspection/lookup", to: "inspections#lookup", as: :inspection_lookup
      get :shipment, to: "shipments#show"
      post :ship, to: "shipments#create"
    end
  end
  resources :orders, only: %i[index new create edit update destroy] do
    resource :allocation, only: %i[show create destroy]
    collection do
      get :import, action: :import_form
      post :import, action: :import_csv
      get :template
    end
  end
  # 外部システム連携用API（APIキー認証、識別子は注文番号・各マスターのコード）
  namespace :api do
    namespace :v1 do
      resources :orders, only: %i[show create update destroy], param: :order_number do
        resource :allocations, only: %i[create destroy]
      end
      resources :products, only: %i[index show create update destroy], param: :code
      resources :warehouses, only: %i[index show create update destroy], param: :code do
        resources :locations, only: %i[index show create update destroy], param: :code do
          resources :shelves, only: %i[index show create update destroy], param: :code
        end
      end
    end
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
