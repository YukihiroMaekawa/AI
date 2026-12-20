Rails.application.routes.draw do
  # Redirect to localhost from 127.0.0.1 to use same IP address with Vite server
  constraints(host: "127.0.0.1") do
    get "(*path)", to: redirect { |params, req| "#{req.protocol}localhost:#{req.port}/#{params[:path]}" }
  end
  root "home#index"
  # ログイン・ログアウト（画面認証。公開APIはAPIキー認証のまま）
  get "login", to: "sessions#new", as: :login
  post "login", to: "sessions#create"
  delete "logout", to: "sessions#destroy", as: :logout
  # ユーザー管理とロール権限（画面ごとのアクセス可否）
  # アカウント認証（認証リンク＋確認コード。未ログインで開く）
  get "confirmation", to: "user_confirmations#show", as: :confirmation
  post "confirmation", to: "user_confirmations#create"
  post "confirmation/resend_code", to: "user_confirmations#resend_code",
       as: :resend_confirmation_code
  # 本人のプロフィール（ヘッダーのユーザー名から。名前変更と
  # パスワード再設定リンクの発行。画面権限の対象外で本人だけが使う）
  get "profile", to: "profiles#show", as: :profile
  patch "profile", to: "profiles#update"
  post "profile/password_reset", to: "profiles#request_password_reset",
       as: :request_profile_password_reset
  resources :users, only: %i[index new create edit update destroy] do
    member do
      post :reissue_confirmation
    end
  end
  resources :roles, only: %i[index new create edit update destroy]
  resources :warehouses, only: %i[index new create edit update destroy]
  resources :areas, only: %i[index new create edit update destroy]
  resources :trucks, only: %i[index new create edit update destroy]
  post "trucks/:id/voice_token", to: "trucks#voice_token", as: :truck_voice_token
  get "truck_mileages", to: "truck_mileages#index", as: :truck_mileages
  post "truck_mileages/initialize", to: "truck_mileages#initialize_mileage",
                                    as: :initialize_truck_mileage
  post "truck_mileages/adjust", to: "truck_mileages#adjust", as: :adjust_truck_mileage
  post "truck_mileages/synchronize", to: "truck_mileages#synchronize",
                                     as: :synchronize_truck_mileage
  get "truck_tracking", to: "truck_tracking#index", as: :truck_tracking
  get "customer_delivery_tracking", to: "customer_delivery_tracking#show",
                                    as: :customer_delivery_tracking
  post "voice_calls/incoming", to: "voice_calls#incoming"
  post "voice_calls/complete", to: "voice_calls#complete"
  resources :vehicle_terminals, only: %i[index new create edit update destroy]
  resources :drivers, only: %i[index new create edit update destroy]
  resources :vehicle_inspection_items, only: %i[index new create edit update destroy]
  get "driver_work_reports", to: "driver_work_reports#index", as: :driver_work_reports
  resources :admin_message_templates, only: %i[index new create edit update destroy]
  resources :driver_message_templates, only: %i[index new create edit update destroy]
  resources :truck_messages, only: %i[index create]
  resources :suppliers, only: %i[index new create edit update destroy] do
    get :network, on: :collection
    # 支払い先への支払いテスト（テスト用ネットワークへ少額送金）
    resources :payment_destinations, only: [],
              controller: "supplier_payment_destinations" do
      member do
        post :payment_test
      end
    end
  end
  resources :customers, only: %i[index show new create edit update destroy] do
    # ポイントの手動増減（入口は CustomerPointAdjustmentsController）
    resource :point_adjustment, only: %i[new create], controller: "customer_point_adjustments"
  end
  resources :artists, only: %i[index new create edit update destroy]
  resources :venues, only: %i[index new create edit update destroy]
  resources :seats, only: %i[index new create edit update destroy]
  resources :tours, only: %i[index new create edit update destroy]
  resources :sales_units, only: %i[index new create edit update destroy]
  resources :performances, only: %i[index new create edit update destroy]
  resources :ticket_applications, only: %i[index create] do
    post :draw, on: :collection
    post :confirm_payment, on: :member
    patch :companions, on: :member
  end
  resources :point_adjustment_requests, only: %i[index show],
            controller: "customer_point_adjustment_requests" do
    member do
      post :approve
      post :reject
    end
  end
  # 顧客へのメール通知（セグメント抽出・選択送信・送信履歴。送信はバッチ）
  resources :customer_mails, only: %i[index show create]
  resources :product_plans, only: %i[index new create edit update destroy]
  # 商品CSV取り込み・書き出し（入口は ProductImports/ExportsController、注文と同じ方式）
  get "products/export", to: "product_exports#export", as: :export_products
  get "products/import", to: "product_imports#import_form", as: :import_products
  post "products/import", to: "product_imports#import_csv"
  get "products/template", to: "product_imports#template", as: :template_products
  resources :products, only: %i[index new create edit update destroy]
  resources :packing_insert_settings, only: %i[index new create edit update destroy]
  # クーポン（発行・対象顧客選択・クーポン商品への紐付け）
  resources :coupons, only: %i[index new create edit update destroy]
  resources :locations, only: %i[index new create edit update destroy]
  get "shelves/qr_labels", to: "shelf_qr_labels#show", as: :shelf_qr_labels
  resources :shelves, only: %i[index new create edit update destroy]
  resources :disposal_reasons, only: %i[index new create edit update destroy]
  resources :return_reasons, only: %i[index new create edit update destroy]
  # 返品履歴の一覧・取消・在庫戻し（登録は箱にネストした単一リソース）
  resources :shipment_returns, only: %i[index destroy] do
    member do
      post :restock
    end
  end
  get "stocks/export", to: "stock_exports#export", as: :export_stocks
  resources :stocks, only: %i[index new create edit update destroy] do
    # 在庫の廃棄（入口は StockDisposalsController）
    resource :disposal, only: %i[new create], controller: "stock_disposals"
  end
  resources :stock_transfers, only: %i[new create]
  resources :stock_placement_suggestions, only: %i[index create]
  # 在庫移動台帳（参照専用の一覧）
  resources :stock_movements, only: %i[index]
  # 棚卸し（倉庫単位。開始・実数入力・確定・取消）
  resources :stocktakings, only: %i[index show create update] do
    member do
      post :complete
      post :cancel
    end
  end
  resources :shipments, only: %i[index]
  post "shipments/bulk", to: "shipments#bulk_ship", as: :bulk_ship_shipments
  resources :truck_dispatches, only: %i[index] do
    collection do
      post :confirm
      post :recalculate
    end
  end
  resources :batch_runs, only: %i[index show] do
    member do
      post :retry_payment_import_row
    end
  end
  resources :payment_receipts, only: %i[index]
  get "ticket_check_ins", to: "ticket_check_ins#index", as: :ticket_check_ins
  post "ticket_check_ins/check_in", to: "ticket_check_ins#check_in",
       as: :check_in_ticket_check_ins
  # 欠品シミュレーション（結果表示と手動実行。自動実行は GoodJob cron）
  resources :shortage_simulations, only: %i[index create]
  # 在庫日数レポート（表示とCSV書き出し）
  get "stock_days_report", to: "stock_days_reports#index", as: :stock_days_report
  get "stock_days_report/export", to: "stock_days_reports#export", as: :export_stock_days_report
  # 滞留在庫レポート（表示とCSV書き出し）
  get "stagnant_stock_report", to: "stagnant_stock_reports#index", as: :stagnant_stock_report
  get "stagnant_stock_report/export", to: "stagnant_stock_reports#export",
      as: :export_stagnant_stock_report
  # ABC分析（表示とCSV書き出し）
  get "abc_report", to: "abc_reports#index", as: :abc_report
  get "abc_report/export", to: "abc_reports#export", as: :export_abc_report
  # 売上管理（期間別・商品別・顧客別の集計表示とCSV書き出し）
  get "sales_report", to: "sales_reports#index", as: :sales_report
  get "sales_report/export", to: "sales_reports#export", as: :export_sales_report
  # 需要予測（SKU別の需要予測とCSV書き出し）
  get "demand_forecast_report", to: "demand_forecast_reports#index",
      as: :demand_forecast_report
  get "demand_forecast_report/export", to: "demand_forecast_reports#export",
      as: :export_demand_forecast_report
  get "truck_fleet_forecast", to: "truck_fleet_forecasts#index",
      as: :truck_fleet_forecast
  post "truck_fleet_forecast/transfer", to: "truck_fleet_forecasts#transfer",
       as: :transfer_truck_fleet_forecast
  resources :purchase_order_suggestions, only: %i[index create]
  # 請求管理（仕入先への支払い通知の発行・一覧・詳細・取消）
  resources :supplier_payment_notices, only: %i[index show create] do
    member do
      post :cancel
    end
  end
  # ポイント負債・利用状況レポート（表示とCSV書き出し）
  get "point_report", to: "point_reports#index", as: :point_report
  get "point_report/export", to: "point_reports#export", as: :export_point_report
  # 問い合わせ分析（分類別・推移・対応時間・注文との関係・発言数・滞留とCSV書き出し）
  # 返品理由集計（期間内の理由別・商品別件数と税込金額、CSV書き出し）
  get "return_reason_report", to: "return_reason_reports#index", as: :return_reason_report
  get "return_reason_report/export", to: "return_reason_reports#export",
      as: :export_return_reason_report
  get "shipment_report", to: "shipment_reports#index", as: :shipment_report
  get "shipment_report/export", to: "shipment_reports#export", as: :export_shipment_report
  get "inquiry_report", to: "inquiry_reports#index", as: :inquiry_report
  get "inquiry_report/export", to: "inquiry_reports#export", as: :export_inquiry_report
  resources :audit_logs, only: %i[index]
  get "audit_logs/dynamodb", to: "audit_logs/dynamodb#index", as: :dynamodb_audit_logs
  get "audit_logs/elasticsearch", to: "audit_logs/elasticsearch#index",
      as: :elasticsearch_audit_logs
  # 問い合わせ管理（画面登録のみ。やり取りはチャット形式のスレッド）
  resources :inquiries, only: %i[index show new create edit update] do
    member do
      post :start
      post :complete
      post :mark_unhandled
      post :reopen
    end
    resources :messages, only: %i[create], controller: "inquiry_messages"
    # AI返信下書きの生成（提案のみ。送信は発言追加で人が行う）
    post "reply_draft", to: "inquiry_reply_drafts#create_draft", as: :reply_draft
  end
  # AIアシスタント照会チャット（専用画面・会話履歴保存・読み取り専用）
  get "ai_assistant", to: "ai_assistant#index", as: :ai_assistant
  post "ai_assistant/conversations", to: "ai_assistant#create", as: :ai_assistant_conversations
  post "ai_assistant/conversations/:id/ask", to: "ai_assistant#ask", as: :ask_ai_assistant_conversation
  delete "ai_assistant/conversations/:id", to: "ai_assistant#destroy", as: :ai_assistant_conversation
  post "ai_assistant/operation_proposals/:id/execute", to: "ai_assistant#execute_operation",
       as: :execute_ai_operation_proposal
  post "ai_assistant/operation_proposals/:id/reject", to: "ai_assistant#reject_operation",
       as: :reject_ai_operation_proposal
  # AI定期レポート（週次自動生成の一覧・本文表示と前週分の手動生成）
  resources :ai_weekly_reports, only: %i[index create]
  resources :ai_agent_requests, only: %i[index show] do
    member do
      post :approve
      post :reject
      post :mark_truck_purchase_order_registered
    end
  end
  # AI異常検知の原因候補の説明生成（検知はサーバー側、説明はGemini）
  post "ai_assistant/anomalies/:kind/explain", to: "ai_assistant#explain_anomaly",
       as: :explain_ai_anomaly
  resources :webhooks, only: %i[index show new create edit update destroy] do
    member do
      post :regenerate_secret
    end
    # 送信履歴（配送）の手動再送
    resources :deliveries, only: [], controller: "webhook_deliveries" do
      member do
        post :resend
      end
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
  # ピッキングリストは箱割り番号単位（入口は伝票出力一覧）
  get "slip_exports/:id/picking_list", to: "picking_lists#show", as: :picking_list
  get "slip_exports/:id/picking_list/pdf", to: "picking_lists#pdf", as: :picking_list_pdf
  # 伝票・検品・出庫は箱（伝票）単位
  resources :shipment_boxes, only: [] do
    # 返品登録（入口は ShipmentReturnsController、廃棄の disposal と同じ方式）
    resource :return, only: %i[new create], controller: "shipment_returns"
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
  # 注文CSV取り込み（入口は OrderImportsController、URLは従来どおり）
  get "orders/export", to: "order_exports#export", as: :export_orders
  get "orders/import", to: "order_imports#import_form", as: :import_orders
  post "orders/import", to: "order_imports#import_csv"
  get "orders/template", to: "order_imports#template", as: :template_orders
  # 注文画面のポイント表示プレビュー（読み取り専用、JSON）
  post "orders/point_preview", to: "order_point_previews#preview", as: :order_point_preview
  resources :orders, only: %i[index new create edit update destroy] do
    member do
      post :issue_tickets
      get :ticket_issuances
    end
    resource :allocation, only: %i[show create destroy]
    # カード登録（Stripe Checkout setup へ遷移し、戻りで完了を反映する）
    resource :card_payment, only: %i[create], controller: "order_card_payments" do
      get :complete
    end
  end
  # Stripe Webhook の受信口（署名検証で認証する。ログイン不要）
  post "stripe/webhook", to: "stripe_webhooks#create", as: :stripe_webhook
  # 入庫予定CSV取り込み（入口は InboundImportsController、注文と同じ方式）
  get "inbound_schedules/export", to: "inbound_schedule_exports#export", as: :export_inbound_schedules
  get "inbound_schedules/import", to: "inbound_imports#import_form", as: :import_inbound_schedules
  post "inbound_schedules/import", to: "inbound_imports#import_csv"
  get "inbound_schedules/template", to: "inbound_imports#template", as: :template_inbound_schedules
  resources :inbound_schedules, only: %i[index new create edit update destroy] do
    # 入庫確定・入庫取消（入口は InboundReceivingsController）
    resource :receiving, only: %i[show create destroy], controller: "inbound_receivings"
  end
  # 発注（入庫予定とは別管理。状態遷移と発注書PDFは member アクション）
  resources :purchase_orders, only: %i[index show new create edit update destroy] do
    member do
      post :place_order
      post :complete
      post :cancel
      get :pdf
    end
  end
  # 外部システム連携用API（APIキー認証、識別子は注文番号・各マスターのコード）
  namespace :api do
    namespace :v1 do
      post "driver_sessions", to: "driver_sessions#create"
      get "driver_session", to: "driver_sessions#show"
      get "driver_session/voice_token", to: "driver_sessions#voice_token"
      get "driver_session/deliveries", to: "driver_deliveries#index"
      patch "driver_session/deliveries/:visit_order/complete", to: "driver_deliveries#complete"
      patch "driver_session/status", to: "driver_messages#update_status"
      get "driver_session/work_session", to: "driver_work_sessions#show"
      post "driver_session/work_session/start", to: "driver_work_sessions#start"
      post "driver_session/work_session/break/start", to: "driver_work_sessions#start_break"
      post "driver_session/work_session/break/end", to: "driver_work_sessions#end_break"
      post "driver_session/work_session/end", to: "driver_work_sessions#finish"
      get "driver_session/work_session/inspection_items",
          to: "driver_work_sessions#inspection_items"
      post "driver_session/work_session/inspection",
           to: "driver_work_sessions#submit_inspection"
      patch "driver_session/location", to: "driver_locations#update"
      resources :driver_messages, only: %i[index create]
      resources :orders, only: %i[show create update destroy], param: :order_number do
        resource :allocations, only: %i[create destroy]
      end
      resources :inbound_schedules, only: %i[show create update destroy], param: :schedule_number do
        resource :receiving, only: %i[create destroy], controller: "inbound_receivings"
      end
      resources :products, only: %i[index show create update destroy], param: :code
      # 在庫照会（読み取り専用。識別子は商品コード、倉庫別内訳つき）
      resources :stocks, only: %i[index show], param: :sku
      resources :suppliers, only: %i[index show create update destroy], param: :code
      resources :customers, only: %i[index show create update destroy], param: :code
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
