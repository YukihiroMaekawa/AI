# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_21_030000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_message_templates", force: :cascade do |t|
    t.text "content", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "ai_agent_requests", force: :cascade do |t|
    t.string "action_type", null: false
    t.string "source_type", null: false
    t.bigint "source_id", null: false
    t.date "detected_on", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.jsonb "payload", default: {}, null: false
    t.jsonb "result_payload", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.string "decision_reason"
    t.datetime "decided_at"
    t.datetime "executed_at"
    t.string "result_message"
    t.bigint "decided_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["action_type", "source_type", "source_id", "detected_on"], name: "index_ai_agent_requests_on_source_and_detection", unique: true
    t.index ["decided_by_id"], name: "index_ai_agent_requests_on_decided_by_id"
    t.index ["status", "created_at"], name: "index_ai_agent_requests_on_status_and_created_at"
    t.check_constraint "action_type::text = 'purchase_order_draft'::text AND source_type::text = 'ProductVariant'::text OR action_type::text = 'delivery_notice_draft'::text AND source_type::text = 'Order'::text OR action_type::text = 'inquiry_reply_draft'::text AND source_type::text = 'Inquiry'::text OR action_type::text = 'truck_purchase_order'::text AND source_type::text = 'Warehouse'::text OR action_type::text = 'stock_move_application'::text AND source_type::text = 'Stock'::text", name: "ai_agent_requests_source_matches_action_check"
    t.check_constraint "action_type::text = ANY (ARRAY['purchase_order_draft'::character varying::text, 'delivery_notice_draft'::character varying::text, 'inquiry_reply_draft'::character varying::text, 'truck_purchase_order'::character varying::text, 'stock_move_application'::character varying::text])", name: "ai_agent_requests_action_type_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'approved'::character varying::text, 'rejected'::character varying::text, 'executed'::character varying::text, 'failed'::character varying::text])", name: "ai_agent_requests_status_check"
  end

  create_table "ai_anomaly_explanations", force: :cascade do |t|
    t.string "kind", null: false
    t.date "detected_on", null: false
    t.string "title", null: false
    t.jsonb "metrics", default: {}, null: false
    t.text "explanation", null: false
    t.string "model", null: false
    t.datetime "generated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["kind", "detected_on"], name: "index_ai_anomaly_explanations_on_kind_and_detected_on", unique: true
  end

  create_table "ai_conversations", force: :cascade do |t|
    t.string "title", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["user_id", "updated_at"], name: "index_ai_conversations_on_user_id_and_updated_at"
    t.index ["user_id"], name: "index_ai_conversations_on_user_id"
  end

  create_table "ai_messages", force: :cascade do |t|
    t.bigint "ai_conversation_id", null: false
    t.string "role", null: false
    t.text "body", null: false
    t.string "error_message"
    t.jsonb "tool_names", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "attachments", default: {}, null: false
    t.index ["ai_conversation_id"], name: "index_ai_messages_on_ai_conversation_id"
  end

  create_table "ai_operation_proposals", force: :cascade do |t|
    t.bigint "ai_message_id", null: false
    t.string "kind", null: false
    t.string "order_number", null: false
    t.string "warehouse_code"
    t.string "summary", null: false
    t.string "status", default: "pending", null: false
    t.string "result_message"
    t.datetime "executed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ai_message_id"], name: "index_ai_operation_proposals_on_ai_message_id"
    t.index ["status"], name: "index_ai_operation_proposals_on_status"
  end

  create_table "ai_weekly_reports", force: :cascade do |t|
    t.date "period_start", null: false
    t.date "period_end", null: false
    t.text "summary", null: false
    t.jsonb "metrics", default: {}, null: false
    t.string "model", null: false
    t.datetime "generated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["period_start", "period_end"], name: "index_ai_weekly_reports_on_period_start_and_period_end", unique: true
    t.check_constraint "period_end >= period_start", name: "ai_weekly_reports_period_order"
  end

  create_table "allocations", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "inspected_at"
    t.bigint "order_line_id", null: false
    t.index ["order_line_id", "stock_id"], name: "index_allocations_on_order_line_id_and_stock_id", unique: true
    t.index ["stock_id"], name: "index_allocations_on_stock_id"
    t.check_constraint "quantity > 0", name: "allocations_quantity_positive"
  end

  create_table "application_choices", force: :cascade do |t|
    t.bigint "ticket_application_id", null: false
    t.bigint "performance_id", null: false
    t.bigint "product_variant_id", null: false
    t.integer "priority", null: false
    t.integer "tax_rate", default: 10, null: false
    t.string "result", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "seat_type", limit: 80
    t.index ["performance_id", "result"], name: "index_application_choices_on_performance_id_and_result"
    t.index ["performance_id"], name: "index_application_choices_on_performance_id"
    t.index ["product_variant_id"], name: "index_application_choices_on_product_variant_id"
    t.index ["ticket_application_id", "performance_id"], name: "index_application_choices_on_application_and_performance", unique: true
    t.index ["ticket_application_id", "priority"], name: "idx_on_ticket_application_id_priority_b4ebb8d8b7", unique: true
    t.index ["ticket_application_id"], name: "index_application_choices_on_ticket_application_id"
    t.check_constraint "priority > 0", name: "application_choices_priority_positive"
    t.check_constraint "result::text = ANY (ARRAY['pending'::character varying::text, 'won'::character varying::text, 'lost'::character varying::text])", name: "application_choices_result_valid"
    t.check_constraint "tax_rate = ANY (ARRAY[8, 10])", name: "application_choices_tax_rate_valid"
  end

  create_table "area_components", force: :cascade do |t|
    t.bigint "area_id", null: false
    t.string "prefecture", null: false
    t.string "municipality"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["area_id", "prefecture", "municipality"], name: "index_area_components_on_area_and_address", unique: true
    t.index ["area_id"], name: "index_area_components_on_area_id"
  end

  create_table "areas", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_areas_on_name", unique: true
  end

  create_table "artists", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_artists_on_code", unique: true
  end

  create_table "audit_logs", force: :cascade do |t|
    t.string "channel", null: false
    t.string "feature", null: false
    t.string "action", null: false
    t.string "subject_type"
    t.bigint "subject_id"
    t.string "subject_label"
    t.string "ip_address"
    t.string "http_method"
    t.string "path"
    t.string "result", null: false
    t.integer "status_code"
    t.jsonb "field_changes", default: {}, null: false
    t.jsonb "details", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.string "user_label"
    t.index ["channel"], name: "index_audit_logs_on_channel"
    t.index ["created_at"], name: "index_audit_logs_on_created_at"
    t.index ["feature", "created_at"], name: "index_audit_logs_on_feature_and_created_at"
    t.index ["subject_type", "subject_id"], name: "index_audit_logs_on_subject_type_and_subject_id"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
  end

  create_table "batch_runs", force: :cascade do |t|
    t.string "kind", null: false
    t.string "status", default: "queued", null: false
    t.integer "total_count"
    t.integer "success_count", default: 0, null: false
    t.integer "failure_count", default: 0, null: false
    t.jsonb "details", default: [], null: false
    t.jsonb "input", default: {}, null: false
    t.text "error_message"
    t.text "payload"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["kind"], name: "index_batch_runs_on_kind"
    t.index ["status"], name: "index_batch_runs_on_status"
  end

  create_table "card_payment_histories", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "kind", null: false
    t.string "status", null: false
    t.integer "amount", null: false
    t.string "stripe_payment_intent_id"
    t.string "message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_card_payment_histories_on_order_id"
    t.check_constraint "amount >= 0", name: "card_payment_histories_amount_non_negative"
    t.check_constraint "kind::text = ANY (ARRAY['authorization'::character varying::text, 'authorization_cancellation'::character varying::text, 'charge'::character varying::text])", name: "card_payment_histories_kind_valid"
    t.check_constraint "status::text = ANY (ARRAY['succeeded'::character varying::text, 'failed'::character varying::text])", name: "card_payment_histories_status_valid"
  end

  create_table "coupon_customers", force: :cascade do |t|
    t.bigint "coupon_id", null: false
    t.bigint "customer_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coupon_id", "customer_id"], name: "index_coupon_customers_on_coupon_id_and_customer_id", unique: true
    t.index ["coupon_id"], name: "index_coupon_customers_on_coupon_id"
    t.index ["customer_id"], name: "index_coupon_customers_on_customer_id"
  end

  create_table "coupons", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.string "discount_type", null: false
    t.integer "discount_value", null: false
    t.date "starts_on", null: false
    t.date "ends_on"
    t.boolean "all_customers", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_coupons_on_code", unique: true
    t.check_constraint "discount_type::text <> 'percentage'::text OR discount_value <= 100", name: "coupons_percentage_at_most_100"
    t.check_constraint "discount_value > 0", name: "coupons_discount_value_positive"
    t.check_constraint "ends_on IS NULL OR ends_on >= starts_on", name: "coupons_period_valid"
  end

  create_table "customer_mail_campaigns", force: :cascade do |t|
    t.string "subject", null: false
    t.text "body", null: false
    t.jsonb "segment_conditions", default: {}, null: false
    t.bigint "batch_run_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_run_id"], name: "index_customer_mail_campaigns_on_batch_run_id"
  end

  create_table "customer_mail_deliveries", force: :cascade do |t|
    t.bigint "customer_mail_campaign_id", null: false
    t.bigint "customer_id", null: false
    t.string "email", null: false
    t.string "status", default: "queued", null: false
    t.datetime "sent_at"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_customer_mail_deliveries_on_customer_id"
    t.index ["customer_mail_campaign_id", "customer_id"], name: "index_customer_mail_deliveries_unique_recipient", unique: true
    t.index ["customer_mail_campaign_id"], name: "index_customer_mail_deliveries_on_customer_mail_campaign_id"
  end

  create_table "customers", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.text "address"
    t.string "phone"
    t.string "email"
    t.integer "point_balance", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "point_revocation_debt", default: 0, null: false
    t.index ["code"], name: "index_customers_on_code", unique: true
    t.check_constraint "point_balance >= 0", name: "customers_point_balance_non_negative"
    t.check_constraint "point_revocation_debt >= 0", name: "customers_point_revocation_debt_non_negative"
  end

  create_table "disposal_reasons", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_disposal_reasons_on_code", unique: true
  end

  create_table "driver_message_templates", force: :cascade do |t|
    t.text "content", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "driver_sessions", force: :cascade do |t|
    t.bigint "vehicle_terminal_id", null: false
    t.bigint "driver_id", null: false
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "stopped", default: false, null: false
    t.datetime "driving_started_at"
    t.index ["driver_id"], name: "index_driver_sessions_on_driver_id"
    t.index ["expires_at"], name: "index_driver_sessions_on_expires_at"
    t.index ["token_digest"], name: "index_driver_sessions_on_token_digest", unique: true
    t.index ["vehicle_terminal_id"], name: "index_driver_sessions_on_vehicle_terminal_id"
  end

  create_table "driver_work_breaks", force: :cascade do |t|
    t.bigint "driver_work_session_id", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["driver_work_session_id"], name: "index_active_driver_work_breaks", unique: true, where: "(ended_at IS NULL)"
    t.index ["driver_work_session_id"], name: "index_driver_work_breaks_on_driver_work_session_id"
  end

  create_table "driver_work_sessions", force: :cascade do |t|
    t.bigint "driver_id", null: false
    t.bigint "vehicle_terminal_id", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["driver_id"], name: "index_active_driver_work_sessions", unique: true, where: "(ended_at IS NULL)"
    t.index ["driver_id"], name: "index_driver_work_sessions_on_driver_id"
    t.index ["vehicle_terminal_id"], name: "index_driver_work_sessions_on_vehicle_terminal_id"
  end

  create_table "drivers", force: :cascade do |t|
    t.string "driver_code", null: false
    t.string "name", null: false
    t.string "phone"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["driver_code"], name: "index_drivers_on_driver_code", unique: true
  end

  create_table "good_job_batches", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.jsonb "serialized_properties"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_discard"
    t.text "callback_queue_name"
    t.integer "callback_priority"
    t.datetime "enqueued_at"
    t.datetime "discarded_at"
    t.datetime "finished_at"
    t.datetime "jobs_finished_at"
    t.index ["created_at", "id"], name: "index_good_job_batches_on_created_at_and_id", order: :desc
    t.index ["finished_at"], name: "index_good_job_batches_on_finished_at", where: "(finished_at IS NOT NULL)"
  end

  create_table "good_job_concurrency_claims", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "job_id", null: false
    t.uuid "locked_by_id"
    t.integer "state", limit: 2, null: false
    t.text "key", null: false
    t.index ["job_id"], name: "index_good_job_concurrency_claims_on_job_id"
    t.index ["key", "job_id"], name: "index_good_job_concurrency_claims_on_key_and_job_id", unique: true
    t.index ["key", "state", "created_at"], name: "index_good_job_concurrency_claims_for_promotion"
    t.index ["locked_by_id"], name: "index_good_job_concurrency_claims_on_locked_by_id", where: "(locked_by_id IS NOT NULL)"
  end

  create_table "good_job_executions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "active_job_id", null: false
    t.text "job_class"
    t.text "queue_name"
    t.jsonb "serialized_params"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.text "error"
    t.integer "error_event", limit: 2
    t.text "error_backtrace", array: true
    t.uuid "process_id"
    t.interval "duration"
    t.index ["active_job_id", "created_at"], name: "index_good_job_executions_on_active_job_id_and_created_at"
    t.index ["created_at"], name: "index_good_job_executions_on_created_at"
    t.index ["process_id", "created_at"], name: "index_good_job_executions_on_process_id_and_created_at"
    t.index ["scheduled_at"], name: "index_good_job_executions_on_scheduled_at"
  end

  create_table "good_job_processes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "state"
    t.integer "lock_type", limit: 2
  end

  create_table "good_job_settings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "key"
    t.jsonb "value"
    t.index ["key"], name: "index_good_job_settings_on_key", unique: true
  end

  create_table "good_jobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.text "queue_name"
    t.integer "priority"
    t.jsonb "serialized_params"
    t.datetime "scheduled_at"
    t.datetime "performed_at"
    t.datetime "finished_at"
    t.text "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "active_job_id"
    t.text "concurrency_key"
    t.text "cron_key"
    t.uuid "retried_good_job_id"
    t.datetime "cron_at"
    t.uuid "batch_id"
    t.uuid "batch_callback_id"
    t.boolean "is_discrete"
    t.integer "executions_count"
    t.text "job_class"
    t.integer "error_event", limit: 2
    t.text "labels", array: true
    t.uuid "locked_by_id"
    t.datetime "locked_at"
    t.integer "lock_type", limit: 2
    t.index ["active_job_id", "created_at"], name: "index_good_jobs_on_active_job_id_and_created_at"
    t.index ["batch_callback_id"], name: "index_good_jobs_on_batch_callback_id", where: "(batch_callback_id IS NOT NULL)"
    t.index ["batch_callback_id"], name: "index_good_jobs_on_batch_callback_id_unfinished", where: "((batch_callback_id IS NOT NULL) AND (finished_at IS NULL))"
    t.index ["batch_id"], name: "index_good_jobs_on_batch_id", where: "(batch_id IS NOT NULL)"
    t.index ["batch_id"], name: "index_good_jobs_on_batch_id_unfinished", where: "((batch_id IS NOT NULL) AND (finished_at IS NULL))"
    t.index ["concurrency_key", "created_at"], name: "index_good_jobs_on_concurrency_key_and_created_at"
    t.index ["concurrency_key"], name: "index_good_jobs_on_concurrency_key_when_unfinished", where: "(finished_at IS NULL)"
    t.index ["created_at"], name: "index_good_jobs_on_created_at"
    t.index ["cron_key", "created_at"], name: "index_good_jobs_on_cron_key_and_created_at_cond", where: "(cron_key IS NOT NULL)"
    t.index ["cron_key", "cron_at"], name: "index_good_jobs_on_cron_key_and_cron_at_cond", unique: true, order: { cron_at: "DESC NULLS LAST" }, where: "(cron_key IS NOT NULL)"
    t.index ["finished_at"], name: "index_good_jobs_jobs_on_finished_at_only", where: "(finished_at IS NOT NULL)"
    t.index ["finished_at"], name: "index_good_jobs_on_discarded", order: :desc, where: "((finished_at IS NOT NULL) AND (error IS NOT NULL))"
    t.index ["id"], name: "index_good_jobs_on_unfinished_or_errored", where: "((finished_at IS NULL) OR (error IS NOT NULL))"
    t.index ["job_class", "finished_at"], name: "index_good_jobs_on_discarded_job_class", where: "((finished_at IS NOT NULL) AND (error IS NOT NULL))"
    t.index ["job_class"], name: "index_good_jobs_on_job_class"
    t.index ["labels"], name: "index_good_jobs_on_labels", where: "(labels IS NOT NULL)", using: :gin
    t.index ["locked_by_id"], name: "index_good_jobs_on_locked_by_id", where: "(locked_by_id IS NOT NULL)"
    t.index ["priority", "created_at"], name: "index_good_job_jobs_for_candidate_lookup", where: "(finished_at IS NULL)"
    t.index ["priority", "scheduled_at", "id"], name: "index_good_jobs_for_candidate_dequeue_unlocked", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["priority", "scheduled_at", "id"], name: "index_good_jobs_on_priority_scheduled_at_unfinished", where: "(finished_at IS NULL)"
    t.index ["queue_name", "priority", "created_at"], name: "index_good_jobs_dequeue_by_queue", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["queue_name", "priority", "scheduled_at"], name: "index_good_jobs_dequeue_by_queue_scheduled_at", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["queue_name", "scheduled_at", "id"], name: "index_good_jobs_on_queue_name_priority_scheduled_at_unfinished", where: "(finished_at IS NULL)"
    t.index ["queue_name"], name: "index_good_jobs_on_queue_name"
    t.index ["scheduled_at", "queue_name"], name: "index_good_jobs_on_scheduled_at_and_queue_name"
    t.index ["scheduled_at"], name: "index_good_jobs_on_scheduled_at", where: "(finished_at IS NULL)"
  end

  create_table "inbound_schedule_lines", force: :cascade do |t|
    t.bigint "inbound_schedule_id", null: false
    t.integer "quantity", null: false
    t.bigint "shelf_id"
    t.datetime "received_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "expiry_date"
    t.bigint "product_variant_id", null: false
    t.index ["inbound_schedule_id", "product_variant_id"], name: "index_inbound_lines_on_schedule_and_variant", unique: true
    t.index ["product_variant_id"], name: "index_inbound_schedule_lines_on_product_variant_id"
    t.index ["shelf_id"], name: "index_inbound_schedule_lines_on_shelf_id"
    t.check_constraint "quantity > 0", name: "inbound_schedule_lines_quantity_positive"
  end

  create_table "inbound_schedules", force: :cascade do |t|
    t.string "schedule_number", null: false
    t.bigint "supplier_id", null: false
    t.bigint "warehouse_id", null: false
    t.date "scheduled_date", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["schedule_number"], name: "index_inbound_schedules_on_schedule_number", unique: true
    t.index ["status", "scheduled_date"], name: "index_inbound_schedules_on_status_and_scheduled_date"
    t.index ["supplier_id"], name: "index_inbound_schedules_on_supplier_id"
    t.index ["warehouse_id"], name: "index_inbound_schedules_on_warehouse_id"
  end

  create_table "inquiries", force: :cascade do |t|
    t.string "subject", null: false
    t.string "customer_name", null: false
    t.string "customer_contact"
    t.string "category", null: false
    t.string "status", default: "unhandled", null: false
    t.bigint "order_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "completed_at"
    t.index ["order_id"], name: "index_inquiries_on_order_id"
    t.index ["status", "completed_at"], name: "index_inquiries_on_status_and_completed_at"
    t.index ["status", "updated_at"], name: "index_inquiries_on_status_and_updated_at"
  end

  create_table "inquiry_messages", force: :cascade do |t|
    t.bigint "inquiry_id", null: false
    t.string "sender_type", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["inquiry_id"], name: "index_inquiry_messages_on_inquiry_id"
  end

  create_table "locations", force: :cascade do |t|
    t.string "code"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "warehouse_id", null: false
    t.integer "priority", default: 100, null: false
    t.index ["warehouse_id", "code"], name: "index_locations_on_warehouse_id_and_code", unique: true
    t.check_constraint "priority > 0", name: "locations_priority_positive"
  end

  create_table "order_lines", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "unit_price"
    t.integer "tax_rate"
    t.bigint "coupon_id"
    t.string "coupon_code"
    t.string "coupon_discount_type"
    t.integer "coupon_discount_value"
    t.integer "coupon_discount_amount", default: 0, null: false
    t.bigint "product_variant_id", null: false
    t.index ["coupon_id"], name: "index_order_lines_on_coupon_id"
    t.index ["order_id", "product_variant_id"], name: "index_order_lines_on_order_id_and_product_variant_id", unique: true
    t.index ["product_variant_id"], name: "index_order_lines_on_product_variant_id"
    t.check_constraint "coupon_discount_amount >= 0", name: "order_lines_coupon_discount_non_negative"
    t.check_constraint "coupon_discount_value >= 0", name: "order_lines_coupon_discount_value_non_negative"
    t.check_constraint "quantity > 0", name: "order_lines_quantity_positive"
    t.check_constraint "tax_rate = ANY (ARRAY[8, 10])", name: "order_lines_tax_rate_valid"
    t.check_constraint "unit_price >= 0", name: "order_lines_unit_price_non_negative"
  end

  create_table "order_payments", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.string "payment_method", null: false
    t.integer "amount", null: false
    t.datetime "received_at", null: false
    t.string "stripe_payment_intent_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_order_payments_on_order_id", unique: true
    t.check_constraint "amount > 0", name: "order_payments_amount_positive"
    t.check_constraint "payment_method::text = ANY (ARRAY['credit_card'::character varying::text, 'bank_transfer'::character varying::text, 'cash_on_delivery'::character varying::text, 'convenience_store'::character varying::text])", name: "order_payments_payment_method_valid"
  end

  create_table "orders", force: :cascade do |t|
    t.string "order_number"
    t.string "recipient_name"
    t.text "recipient_address"
    t.string "recipient_phone"
    t.date "delivery_date"
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "carrier"
    t.bigint "warehouse_id"
    t.bigint "customer_id", null: false
    t.integer "used_points", default: 0, null: false
    t.integer "earned_points", default: 0, null: false
    t.datetime "points_earned_at"
    t.datetime "points_refunded_at"
    t.string "payment_method", null: false
    t.string "payment_status", default: "unpaid", null: false
    t.string "stripe_setup_session_id"
    t.string "stripe_payment_intent_id"
    t.integer "paid_amount"
    t.datetime "paid_at"
    t.string "stripe_customer_id"
    t.string "stripe_payment_method_id"
    t.datetime "card_authorized_at"
    t.string "delivery_time_slot"
    t.decimal "recipient_latitude", precision: 10, scale: 7
    t.decimal "recipient_longitude", precision: 10, scale: 7
    t.datetime "ticket_issued_at"
    t.datetime "arrival_window_start_at"
    t.datetime "arrival_window_end_at"
    t.index ["customer_id"], name: "index_orders_on_customer_id"
    t.index ["order_number"], name: "index_orders_on_order_number", unique: true
    t.index ["status", "delivery_date"], name: "index_orders_on_status_and_delivery_date"
    t.index ["stripe_setup_session_id"], name: "index_orders_on_stripe_setup_session_id", unique: true, where: "(stripe_setup_session_id IS NOT NULL)"
    t.index ["warehouse_id"], name: "index_orders_on_warehouse_id"
    t.check_constraint "arrival_window_start_at IS NULL AND arrival_window_end_at IS NULL OR arrival_window_start_at IS NOT NULL AND arrival_window_end_at IS NOT NULL AND arrival_window_start_at < arrival_window_end_at", name: "orders_arrival_window_valid"
    t.check_constraint "earned_points >= 0", name: "orders_earned_points_non_negative"
    t.check_constraint "paid_amount IS NULL OR paid_amount >= 0", name: "orders_paid_amount_non_negative"
    t.check_constraint "payment_method::text = ANY (ARRAY['credit_card'::character varying::text, 'bank_transfer'::character varying::text, 'cash_on_delivery'::character varying::text, 'convenience_store'::character varying::text])", name: "orders_payment_method_valid"
    t.check_constraint "payment_status::text = ANY (ARRAY['unpaid'::character varying::text, 'paid'::character varying::text, 'failed'::character varying::text])", name: "orders_payment_status_valid"
    t.check_constraint "used_points >= 0", name: "orders_used_points_non_negative"
  end

  create_table "packing_insert_setting_items", force: :cascade do |t|
    t.bigint "packing_insert_setting_id", null: false
    t.bigint "product_registry_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["packing_insert_setting_id", "product_registry_id"], name: "idx_packing_insert_items_registry"
    t.index ["packing_insert_setting_id"], name: "idx_packing_insert_items_setting"
    t.index ["product_registry_id"], name: "index_packing_insert_setting_items_on_product_registry_id"
    t.check_constraint "quantity > 0", name: "packing_insert_setting_items_quantity_positive"
  end

  create_table "packing_insert_settings", force: :cascade do |t|
    t.string "target_type", null: false
    t.bigint "product_id"
    t.bigint "product_plan_id"
    t.bigint "customer_id"
    t.date "starts_on"
    t.date "ends_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_packing_insert_settings_on_customer_id"
    t.index ["product_id"], name: "index_packing_insert_settings_on_product_id"
    t.index ["product_plan_id"], name: "index_packing_insert_settings_on_product_plan_id"
    t.check_constraint "starts_on IS NULL OR ends_on IS NULL OR ends_on >= starts_on", name: "packing_insert_settings_period_valid"
    t.check_constraint "target_type::text = ANY (ARRAY['all_orders'::character varying::text, 'product'::character varying::text, 'product_plan'::character varying::text, 'customer'::character varying::text])", name: "packing_insert_settings_target_type_valid"
  end

  create_table "packing_runs", force: :cascade do |t|
    t.datetime "exported_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "payment_import_files", force: :cascade do |t|
    t.string "object_key", null: false
    t.string "payment_method", null: false
    t.bigint "batch_run_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_run_id"], name: "index_payment_import_files_on_batch_run_id"
    t.index ["object_key"], name: "index_payment_import_files_on_object_key", unique: true
    t.check_constraint "payment_method::text = ANY (ARRAY['bank_transfer'::character varying::text, 'cash_on_delivery'::character varying::text, 'convenience_store'::character varying::text])", name: "payment_import_files_payment_method_valid"
  end

  create_table "payment_import_rows", force: :cascade do |t|
    t.bigint "payment_import_file_id", null: false
    t.bigint "batch_run_id", null: false
    t.integer "line_number", null: false
    t.string "payment_method", null: false
    t.jsonb "raw_data", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.text "error_message"
    t.bigint "payment_receipt_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_run_id"], name: "index_payment_import_rows_on_batch_run_id"
    t.index ["payment_import_file_id", "line_number"], name: "index_payment_import_rows_on_file_and_line", unique: true
    t.index ["payment_import_file_id"], name: "index_payment_import_rows_on_payment_import_file_id"
    t.index ["payment_receipt_id"], name: "index_payment_import_rows_on_payment_receipt_id"
    t.check_constraint "line_number > 1", name: "payment_import_rows_line_number_positive"
    t.check_constraint "payment_method::text = ANY (ARRAY['bank_transfer'::character varying::text, 'cash_on_delivery'::character varying::text, 'convenience_store'::character varying::text])", name: "payment_import_rows_payment_method_valid"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'imported'::character varying::text, 'failed'::character varying::text])", name: "payment_import_rows_status_valid"
  end

  create_table "payment_receipts", force: :cascade do |t|
    t.string "unique_key", null: false
    t.string "payment_method", null: false
    t.string "order_number", null: false
    t.integer "amount", null: false
    t.datetime "received_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "match_status", default: "unmatched", null: false
    t.string "match_reason"
    t.index ["unique_key"], name: "index_payment_receipts_on_unique_key", unique: true
    t.check_constraint "amount > 0", name: "payment_receipts_amount_positive"
    t.check_constraint "match_reason IS NULL OR (match_reason::text = ANY (ARRAY['order_not_found'::character varying::text, 'already_paid'::character varying::text, 'amount_mismatch'::character varying::text, 'payment_method_mismatch'::character varying::text]))", name: "payment_receipts_match_reason_valid"
    t.check_constraint "match_status::text = ANY (ARRAY['matched'::character varying::text, 'unmatched'::character varying::text, 'mismatch'::character varying::text])", name: "payment_receipts_match_status_valid"
    t.check_constraint "payment_method::text = ANY (ARRAY['bank_transfer'::character varying::text, 'cash_on_delivery'::character varying::text, 'convenience_store'::character varying::text])", name: "payment_receipts_payment_method_valid"
  end

  create_table "performances", force: :cascade do |t|
    t.bigint "tour_id", null: false
    t.bigint "venue_id", null: false
    t.string "code", null: false
    t.datetime "starts_at", null: false
    t.integer "ticket_capacity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tour_id", "code"], name: "index_performances_on_tour_id_and_code", unique: true
    t.index ["tour_id"], name: "index_performances_on_tour_id"
    t.index ["venue_id"], name: "index_performances_on_venue_id"
    t.check_constraint "ticket_capacity > 0", name: "performances_ticket_capacity_positive"
  end

  create_table "point_adjustment_requests", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.bigint "requester_id", null: false
    t.bigint "approver_id", null: false
    t.string "direction", null: false
    t.integer "points", null: false
    t.string "reason"
    t.string "status", default: "pending", null: false
    t.string "decision_reason"
    t.datetime "decided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["approver_id", "status", "created_at"], name: "index_point_adjustment_requests_for_approver"
    t.index ["customer_id"], name: "index_point_adjustment_requests_on_customer_id"
    t.index ["requester_id", "status", "created_at"], name: "index_point_adjustment_requests_for_requester"
    t.check_constraint "direction::text = ANY (ARRAY['increase'::character varying::text, 'decrease'::character varying::text])", name: "point_adjustment_requests_direction_check"
    t.check_constraint "points > 0", name: "point_adjustment_requests_points_check"
    t.check_constraint "requester_id <> approver_id", name: "point_adjustment_requests_separation_check"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'approved'::character varying::text, 'rejected'::character varying::text])", name: "point_adjustment_requests_status_check"
  end

  create_table "point_expiry_notices", force: :cascade do |t|
    t.bigint "point_lot_id", null: false
    t.integer "notice_days", null: false
    t.string "status", default: "queued", null: false
    t.string "email", null: false
    t.datetime "sent_at"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["point_lot_id", "notice_days"], name: "index_point_expiry_notices_unique_lot_timing", unique: true
    t.index ["point_lot_id"], name: "index_point_expiry_notices_on_point_lot_id"
    t.check_constraint "notice_days > 0", name: "point_expiry_notices_notice_days_positive"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'sent'::character varying::text, 'failed'::character varying::text])", name: "point_expiry_notices_status_valid"
  end

  create_table "point_lot_consumptions", force: :cascade do |t|
    t.bigint "point_transaction_id", null: false
    t.bigint "point_lot_id", null: false
    t.integer "points", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["point_lot_id"], name: "index_point_lot_consumptions_on_point_lot_id"
    t.index ["point_transaction_id", "point_lot_id"], name: "index_point_lot_consumptions_on_transaction_and_lot", unique: true
    t.index ["point_transaction_id"], name: "index_point_lot_consumptions_on_point_transaction_id"
    t.check_constraint "points > 0", name: "point_lot_consumptions_points_positive"
  end

  create_table "point_lots", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.bigint "point_transaction_id"
    t.string "source_kind", null: false
    t.integer "granted_points", null: false
    t.integer "remaining_points", null: false
    t.date "expires_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "expires_on"], name: "index_point_lots_on_customer_id_and_expires_on"
    t.index ["customer_id"], name: "index_point_lots_on_customer_id"
    t.index ["expires_on"], name: "index_point_lots_on_expires_on_with_remaining", where: "(remaining_points > 0)"
    t.index ["point_transaction_id"], name: "index_point_lots_on_point_transaction_id"
    t.check_constraint "granted_points > 0", name: "point_lots_granted_points_positive"
    t.check_constraint "remaining_points >= 0 AND remaining_points <= granted_points", name: "point_lots_remaining_points_range"
  end

  create_table "point_transactions", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.bigint "order_id"
    t.string "order_number"
    t.string "kind", null: false
    t.integer "points", null: false
    t.integer "balance_after", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "reason"
    t.index ["customer_id", "created_at"], name: "index_point_transactions_on_customer_id_and_created_at"
    t.index ["customer_id"], name: "index_point_transactions_on_customer_id"
    t.index ["order_id", "kind"], name: "index_point_transactions_on_order_id_and_kind"
    t.index ["order_id", "kind"], name: "index_point_transactions_on_order_id_earned_unique", unique: true, where: "((order_id IS NOT NULL) AND ((kind)::text = 'earned'::text))"
    t.index ["order_id"], name: "index_point_transactions_on_order_id"
    t.check_constraint "balance_after >= 0", name: "point_transactions_balance_after_non_negative"
    t.check_constraint "points > 0", name: "point_transactions_points_positive"
  end

  create_table "product_plans", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.date "sales_start_on"
    t.date "sales_end_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "artist_id"
    t.string "sales_type", default: "standard", null: false
    t.string "ticket_issuance_method"
    t.bigint "sales_unit_id"
    t.index ["artist_id"], name: "index_product_plans_on_artist_id"
    t.index ["code"], name: "index_product_plans_on_code", unique: true
    t.index ["sales_unit_id"], name: "index_product_plans_on_sales_unit_id"
    t.check_constraint "sales_start_on IS NULL OR sales_end_on IS NULL OR sales_end_on >= sales_start_on", name: "product_plans_sales_period_valid"
    t.check_constraint "sales_type::text <> 'ticket'::text OR artist_id IS NOT NULL AND ticket_issuance_method IS NOT NULL", name: "product_plans_ticket_details_required"
    t.check_constraint "sales_type::text = 'ticket'::text OR ticket_issuance_method IS NULL", name: "product_plans_ticket_issuance_method_only_for_tickets"
    t.check_constraint "sales_type::text = ANY (ARRAY['standard'::character varying::text, 'ticket'::character varying::text])", name: "product_plans_sales_type_valid"
    t.check_constraint "ticket_issuance_method IS NULL OR (ticket_issuance_method::text = ANY (ARRAY['qr'::character varying::text, 'paper'::character varying::text, 'convenience_store'::character varying::text]))", name: "product_plans_ticket_issuance_method_valid"
  end

  create_table "product_registries", force: :cascade do |t|
    t.bigint "product_variant_id", null: false
    t.boolean "hazardous", default: false, null: false
    t.boolean "fragile", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "category"
    t.integer "weight_grams"
    t.string "packing_type"
    t.boolean "mail_delivery", default: false, null: false
    t.boolean "cool_delivery", default: false, null: false
    t.integer "volume_rate"
    t.integer "low_stock_threshold"
    t.bigint "default_supplier_id"
    t.boolean "coupon", default: false, null: false
    t.boolean "subscription_delivery", default: false, null: false
    t.integer "packaging_size", default: 100
    t.boolean "insert_item", default: false, null: false
    t.boolean "artist_ticket", default: false, null: false
    t.index ["default_supplier_id"], name: "index_product_registries_on_default_supplier_id"
    t.index ["product_variant_id"], name: "index_product_registries_on_product_variant_id", unique: true
    t.check_constraint "NOT (mail_delivery AND cool_delivery)", name: "product_registries_delivery_flags_exclusive"
    t.check_constraint "low_stock_threshold >= 0", name: "product_registries_low_stock_threshold_non_negative"
    t.check_constraint "packaging_size = ANY (ARRAY[80, 100, 200])", name: "product_registries_packaging_size_valid"
    t.check_constraint "volume_rate >= 1 AND volume_rate <= 100", name: "product_registries_volume_rate_range"
    t.check_constraint "weight_grams > 0", name: "product_registries_weight_grams_positive"
  end

  create_table "product_variant_coupons", force: :cascade do |t|
    t.bigint "coupon_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "product_variant_id", null: false
    t.index ["coupon_id"], name: "index_product_variant_coupons_on_coupon_id"
    t.index ["product_variant_id", "coupon_id"], name: "index_product_variant_coupons_on_variant_and_coupon", unique: true
    t.index ["product_variant_id"], name: "index_product_variant_coupons_on_product_variant_id"
  end

  create_table "product_variant_stocks", force: :cascade do |t|
    t.integer "quantity", default: 0, null: false
    t.integer "allocated_quantity", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "warehouse_id", null: false
    t.bigint "product_variant_id", null: false
    t.index ["product_variant_id", "warehouse_id"], name: "index_product_variant_stocks_on_variant_and_warehouse", unique: true
    t.index ["product_variant_id"], name: "index_product_variant_stocks_on_product_variant_id"
    t.index ["warehouse_id"], name: "index_product_variant_stocks_on_warehouse_id"
    t.check_constraint "allocated_quantity >= 0", name: "product_variant_stocks_allocated_quantity_non_negative"
    t.check_constraint "quantity >= 0", name: "product_variant_stocks_quantity_non_negative"
  end

  create_table "product_variants", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.string "sales_code", null: false
    t.string "sku", null: false
    t.string "color"
    t.string "size"
    t.integer "price"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "tax_rate", default: 10, null: false
    t.string "ticket_type"
    t.index ["product_id", "ticket_type"], name: "index_product_variants_on_product_id_and_ticket_type", unique: true, where: "(ticket_type IS NOT NULL)"
    t.index ["product_id"], name: "index_product_variants_on_product_id"
    t.index ["sales_code"], name: "index_product_variants_on_sales_code", unique: true
    t.index ["sku"], name: "index_product_variants_on_sku", unique: true
    t.check_constraint "price >= 0", name: "product_variants_price_non_negative"
    t.check_constraint "tax_rate = ANY (ARRAY[8, 10])", name: "product_variants_tax_rate_valid"
  end

  create_table "products", force: :cascade do |t|
    t.string "code"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "product_plan_id"
    t.bigint "venue_id"
    t.index ["code"], name: "index_products_on_code", unique: true
    t.index ["product_plan_id"], name: "index_products_on_product_plan_id"
    t.index ["venue_id"], name: "index_products_on_venue_id"
  end

  create_table "purchase_order_lines", force: :cascade do |t|
    t.bigint "purchase_order_id", null: false
    t.integer "quantity", null: false
    t.integer "unit_price", null: false
    t.integer "tax_rate", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "product_variant_id", null: false
    t.index ["product_variant_id"], name: "index_purchase_order_lines_on_product_variant_id"
    t.index ["purchase_order_id"], name: "index_purchase_order_lines_on_purchase_order_id"
    t.check_constraint "quantity > 0", name: "purchase_order_lines_quantity_positive"
    t.check_constraint "tax_rate = ANY (ARRAY[8, 10])", name: "purchase_order_lines_tax_rate_valid"
    t.check_constraint "unit_price >= 0", name: "purchase_order_lines_unit_price_non_negative"
  end

  create_table "purchase_orders", force: :cascade do |t|
    t.string "order_number", null: false
    t.bigint "supplier_id", null: false
    t.bigint "warehouse_id", null: false
    t.date "order_date", null: false
    t.date "desired_delivery_date", null: false
    t.string "status", default: "draft", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_number"], name: "index_purchase_orders_on_order_number", unique: true
    t.index ["supplier_id"], name: "index_purchase_orders_on_supplier_id"
    t.index ["warehouse_id"], name: "index_purchase_orders_on_warehouse_id"
  end

  create_table "return_reasons", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_return_reasons_on_code", unique: true
  end

  create_table "role_permissions", force: :cascade do |t|
    t.bigint "role_id", null: false
    t.string "screen_key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "can_read", default: true, null: false
    t.boolean "can_create", default: true, null: false
    t.boolean "can_update", default: true, null: false
    t.boolean "can_destroy", default: true, null: false
    t.index ["role_id", "screen_key"], name: "index_role_permissions_on_role_id_and_screen_key", unique: true
    t.index ["role_id"], name: "index_role_permissions_on_role_id"
    t.check_constraint "can_read OR NOT can_create AND NOT can_update AND NOT can_destroy", name: "role_permissions_read_required_for_operations"
  end

  create_table "roles", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["admin"], name: "index_roles_on_admin_unique", unique: true, where: "admin"
    t.index ["name"], name: "index_roles_on_name", unique: true
  end

  create_table "sales_records", force: :cascade do |t|
    t.date "sale_date", null: false
    t.string "kind", null: false
    t.bigint "customer_id", null: false
    t.bigint "order_id"
    t.string "order_number", null: false
    t.bigint "order_line_id"
    t.string "product_code", null: false
    t.string "product_name", null: false
    t.bigint "shipment_return_id"
    t.integer "quantity", null: false
    t.integer "unit_price", null: false
    t.integer "tax_rate", null: false
    t.integer "amount_excluding_tax", null: false
    t.integer "tax_amount", null: false
    t.integer "amount_including_tax", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "product_variant_id"
    t.string "sales_code", null: false
    t.string "sku", null: false
    t.string "color"
    t.string "size"
    t.index ["customer_id", "sale_date"], name: "index_sales_records_on_customer_id_and_sale_date"
    t.index ["customer_id"], name: "index_sales_records_on_customer_id"
    t.index ["order_id"], name: "index_sales_records_on_order_id"
    t.index ["order_line_id"], name: "index_sales_records_on_order_line_id"
    t.index ["order_line_id"], name: "index_sales_records_on_sale_order_line", unique: true, where: "(((kind)::text = 'sale'::text) AND (order_line_id IS NOT NULL))"
    t.index ["product_variant_id", "sale_date"], name: "index_sales_records_on_product_variant_id_and_sale_date"
    t.index ["product_variant_id"], name: "index_sales_records_on_product_variant_id"
    t.index ["sale_date"], name: "index_sales_records_on_sale_date"
    t.index ["shipment_return_id", "order_line_id"], name: "index_sales_records_on_return_and_order_line", unique: true, where: "(((kind)::text = 'return'::text) AND (shipment_return_id IS NOT NULL) AND (order_line_id IS NOT NULL))"
    t.index ["shipment_return_id"], name: "index_sales_records_on_shipment_return_id"
    t.check_constraint "amount_including_tax = (amount_excluding_tax + tax_amount)", name: "sales_records_amount_consistency"
    t.check_constraint "kind::text = 'sale'::text AND quantity > 0 OR kind::text = 'return'::text AND quantity < 0", name: "sales_records_quantity_sign"
    t.check_constraint "kind::text = ANY (ARRAY['sale'::character varying::text, 'return'::character varying::text])", name: "sales_records_kind_valid"
    t.check_constraint "tax_rate = ANY (ARRAY[8, 10])", name: "sales_records_tax_rate_valid"
    t.check_constraint "unit_price >= 0", name: "sales_records_unit_price_non_negative"
  end

  create_table "sales_units", force: :cascade do |t|
    t.bigint "tour_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "sale_method", default: "first_come", null: false
    t.datetime "application_starts_at"
    t.datetime "application_ends_at"
    t.datetime "draw_at"
    t.datetime "payment_deadline_at"
    t.integer "price"
    t.string "target_audience"
    t.datetime "lottery_drawn_at"
    t.datetime "lottery_batch_started_at"
    t.boolean "seat_type_selection_enabled", default: false, null: false
    t.index ["sale_method", "draw_at", "lottery_drawn_at"], name: "index_sales_units_for_lottery_schedule"
    t.index ["tour_id", "code"], name: "index_sales_units_on_tour_id_and_code", unique: true
    t.index ["tour_id"], name: "index_sales_units_on_tour_id"
    t.check_constraint "price IS NULL OR price > 0", name: "sales_units_price_positive"
    t.check_constraint "sale_method::text = ANY (ARRAY['lottery'::character varying::text, 'first_come'::character varying::text])", name: "sales_units_sale_method_valid"
  end

  create_table "seats", force: :cascade do |t|
    t.bigint "venue_id", null: false
    t.string "seat_type", limit: 80, null: false
    t.integer "row_number", null: false
    t.integer "seat_number", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["venue_id", "seat_type", "row_number", "seat_number"], name: "index_seats_on_venue_type_row_number", unique: true
    t.index ["venue_id"], name: "index_seats_on_venue_id"
    t.check_constraint "row_number > 0 AND seat_number > 0", name: "seats_row_and_number_positive"
  end

  create_table "shelves", force: :cascade do |t|
    t.bigint "location_id", null: false
    t.string "code"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["location_id", "code"], name: "index_shelves_on_location_id_and_code", unique: true
  end

  create_table "shipment_box_inserts", force: :cascade do |t|
    t.bigint "shipment_box_id", null: false
    t.bigint "order_id", null: false
    t.bigint "product_registry_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_shipment_box_inserts_on_order_id"
    t.index ["product_registry_id"], name: "index_shipment_box_inserts_on_product_registry_id"
    t.index ["shipment_box_id", "order_id", "product_registry_id"], name: "idx_shipment_box_inserts_unique", unique: true
    t.index ["shipment_box_id"], name: "index_shipment_box_inserts_on_shipment_box_id"
    t.check_constraint "quantity > 0", name: "shipment_box_inserts_quantity_positive"
  end

  create_table "shipment_box_items", force: :cascade do |t|
    t.bigint "shipment_box_id", null: false
    t.bigint "allocation_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "source_shelf_id", null: false
    t.date "source_expiry_date"
    t.index ["allocation_id"], name: "index_shipment_box_items_on_allocation_id"
    t.index ["shipment_box_id"], name: "index_shipment_box_items_on_shipment_box_id"
    t.index ["source_shelf_id"], name: "index_shipment_box_items_on_source_shelf_id"
    t.check_constraint "quantity > 0", name: "shipment_box_items_quantity_positive"
  end

  create_table "shipment_boxes", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.integer "sequence", null: false
    t.string "delivery_type", null: false
    t.string "slip_number", null: false
    t.string "status", default: "packed", null: false
    t.datetime "shipped_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "packing_run_id", null: false
    t.bigint "truck_id"
    t.integer "visit_order"
    t.datetime "delivered_at"
    t.index ["order_id", "sequence"], name: "index_shipment_boxes_on_order_id_and_sequence", unique: true
    t.index ["packing_run_id"], name: "index_shipment_boxes_on_packing_run_id"
    t.index ["slip_number"], name: "index_shipment_boxes_on_slip_number", unique: true
    t.index ["status", "shipped_at"], name: "index_shipment_boxes_on_status_and_shipped_at"
    t.index ["truck_id", "visit_order"], name: "index_shipment_boxes_on_truck_id_and_visit_order"
    t.index ["truck_id"], name: "index_shipment_boxes_on_truck_id"
    t.check_constraint "sequence > 0", name: "shipment_boxes_sequence_positive"
    t.check_constraint "truck_id IS NULL AND visit_order IS NULL OR truck_id IS NOT NULL AND visit_order > 0", name: "shipment_boxes_truck_visit_order_valid"
  end

  create_table "shipment_returns", force: :cascade do |t|
    t.bigint "shipment_box_id", null: false
    t.bigint "return_reason_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "restocked_at"
    t.index ["return_reason_id"], name: "index_shipment_returns_on_return_reason_id"
    t.index ["shipment_box_id"], name: "index_shipment_returns_on_shipment_box_id", unique: true
  end

  create_table "shortage_simulation_results", force: :cascade do |t|
    t.bigint "shortage_simulation_run_id", null: false
    t.bigint "order_id"
    t.string "order_number", null: false
    t.date "delivery_date", null: false
    t.string "status", null: false
    t.date "available_date"
    t.boolean "in_time"
    t.jsonb "shortages", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_shortage_simulation_results_on_order_id"
    t.index ["shortage_simulation_run_id"], name: "idx_on_shortage_simulation_run_id_4bece03e8e"
    t.index ["status"], name: "index_shortage_simulation_results_on_status"
  end

  create_table "shortage_simulation_runs", force: :cascade do |t|
    t.bigint "batch_run_id", null: false
    t.string "trigger", null: false
    t.integer "orders_count", default: 0, null: false
    t.integer "allocatable_count", default: 0, null: false
    t.integer "inbound_covered_count", default: 0, null: false
    t.integer "shortage_count", default: 0, null: false
    t.datetime "executed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_run_id"], name: "index_shortage_simulation_runs_on_batch_run_id", unique: true
  end

  create_table "stock_disposals", force: :cascade do |t|
    t.bigint "stock_id", null: false
    t.bigint "disposal_reason_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["disposal_reason_id"], name: "index_stock_disposals_on_disposal_reason_id"
    t.index ["stock_id"], name: "index_stock_disposals_on_stock_id"
    t.check_constraint "quantity > 0", name: "stock_disposals_quantity_positive"
  end

  create_table "stock_movements", force: :cascade do |t|
    t.bigint "product_variant_id"
    t.bigint "shelf_id"
    t.string "sku", null: false
    t.string "product_label", null: false
    t.string "shelf_label", null: false
    t.string "lot_number"
    t.date "expiry_date"
    t.string "kind", null: false
    t.integer "quantity_delta", null: false
    t.integer "quantity_after", null: false
    t.string "reference_label"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_stock_movements_on_created_at"
    t.index ["kind"], name: "index_stock_movements_on_kind"
    t.index ["product_variant_id"], name: "index_stock_movements_on_product_variant_id"
    t.index ["shelf_id"], name: "index_stock_movements_on_shelf_id"
    t.check_constraint "kind::text = ANY (ARRAY['inbound'::character varying::text, 'inbound_cancellation'::character varying::text, 'shipment'::character varying::text, 'return_restock'::character varying::text, 'disposal'::character varying::text, 'transfer_out'::character varying::text, 'transfer_in'::character varying::text, 'registration'::character varying::text, 'adjustment'::character varying::text, 'stocktaking'::character varying::text])", name: "stock_movements_kind_valid"
    t.check_constraint "quantity_after >= 0", name: "stock_movements_quantity_after_non_negative"
    t.check_constraint "quantity_delta <> 0", name: "stock_movements_quantity_delta_non_zero"
  end

  create_table "stocks", force: :cascade do |t|
    t.bigint "shelf_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "allocated_quantity", default: 0, null: false
    t.string "lot_number"
    t.date "expiry_date"
    t.integer "expired_quantity", default: 0, null: false
    t.bigint "product_variant_id", null: false
    t.index ["expiry_date"], name: "index_stocks_on_expiry_date", where: "(expiry_date IS NOT NULL)"
    t.index ["lot_number"], name: "index_stocks_on_lot_number", unique: true
    t.index ["product_variant_id", "shelf_id", "expiry_date"], name: "index_stocks_on_variant_shelf_and_expiry", unique: true, nulls_not_distinct: true
    t.index ["product_variant_id"], name: "index_stocks_on_product_variant_id"
    t.index ["shelf_id"], name: "index_stocks_on_shelf_id"
    t.check_constraint "allocated_quantity >= 0", name: "stocks_allocated_quantity_non_negative"
    t.check_constraint "expired_quantity >= 0", name: "stocks_expired_quantity_non_negative"
    t.check_constraint "quantity >= 0", name: "stocks_quantity_non_negative"
  end

  create_table "stocktaking_lines", force: :cascade do |t|
    t.bigint "stocktaking_id", null: false
    t.bigint "stock_id"
    t.bigint "product_variant_id"
    t.bigint "shelf_id"
    t.string "sku", null: false
    t.string "product_label", null: false
    t.string "shelf_label", null: false
    t.string "lot_number"
    t.date "expiry_date"
    t.integer "book_quantity", null: false
    t.integer "allocated_quantity", default: 0, null: false
    t.integer "counted_quantity"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_variant_id"], name: "index_stocktaking_lines_on_product_variant_id"
    t.index ["shelf_id"], name: "index_stocktaking_lines_on_shelf_id"
    t.index ["stock_id"], name: "index_stocktaking_lines_on_stock_id"
    t.index ["stocktaking_id", "stock_id"], name: "index_stocktaking_lines_on_stocktaking_and_stock", unique: true, where: "(stock_id IS NOT NULL)"
    t.index ["stocktaking_id"], name: "index_stocktaking_lines_on_stocktaking_id"
    t.check_constraint "allocated_quantity >= 0", name: "stocktaking_lines_allocated_quantity_non_negative"
    t.check_constraint "book_quantity >= 0", name: "stocktaking_lines_book_quantity_non_negative"
    t.check_constraint "counted_quantity IS NULL OR counted_quantity >= 0", name: "stocktaking_lines_counted_quantity_non_negative"
  end

  create_table "stocktakings", force: :cascade do |t|
    t.bigint "warehouse_id", null: false
    t.string "status", default: "counting", null: false
    t.datetime "completed_at"
    t.datetime "cancelled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_stocktakings_on_status"
    t.index ["warehouse_id"], name: "index_stocktakings_on_warehouse_id"
    t.check_constraint "status::text = ANY (ARRAY['counting'::character varying::text, 'completed'::character varying::text, 'cancelled'::character varying::text])", name: "stocktakings_status_valid"
  end

  create_table "supplier_payment_destinations", force: :cascade do |t|
    t.bigint "supplier_id", null: false
    t.string "currency", null: false
    t.string "address", null: false
    t.string "network", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["supplier_id", "currency", "address"], name: "index_payment_destinations_on_supplier_currency_address", unique: true
    t.index ["supplier_id"], name: "index_supplier_payment_destinations_on_supplier_id"
  end

  create_table "supplier_payment_notice_lines", force: :cascade do |t|
    t.bigint "supplier_payment_notice_id", null: false
    t.bigint "purchase_order_id"
    t.bigint "purchase_order_line_id"
    t.string "order_number", null: false
    t.date "order_date", null: false
    t.string "warehouse_label", null: false
    t.string "product_code", null: false
    t.string "product_name", null: false
    t.string "sales_code", null: false
    t.string "sku", null: false
    t.string "color"
    t.string "size"
    t.integer "quantity", null: false
    t.integer "unit_price", null: false
    t.integer "tax_rate", null: false
    t.integer "amount_excluding_tax", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["purchase_order_id"], name: "index_supplier_payment_notice_lines_on_purchase_order_id"
    t.index ["purchase_order_line_id"], name: "index_supplier_payment_notice_lines_on_purchase_order_line_id"
    t.index ["supplier_payment_notice_id"], name: "idx_on_supplier_payment_notice_id_25077e35d3"
    t.check_constraint "amount_excluding_tax = (quantity * unit_price)", name: "payment_notice_lines_amount_consistent"
    t.check_constraint "quantity > 0", name: "payment_notice_lines_quantity_positive"
    t.check_constraint "unit_price >= 0", name: "payment_notice_lines_unit_price_non_negative"
  end

  create_table "supplier_payment_notices", force: :cascade do |t|
    t.string "number", null: false
    t.bigint "supplier_id"
    t.string "supplier_code", null: false
    t.string "supplier_name", null: false
    t.integer "closing_day", null: false
    t.date "period_from", null: false
    t.date "period_to", null: false
    t.string "status", default: "issued", null: false
    t.datetime "issued_at", null: false
    t.datetime "cancelled_at"
    t.integer "amount_excluding_tax", null: false
    t.integer "tax_amount", null: false
    t.integer "amount_including_tax", null: false
    t.jsonb "tax_breakdown", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["number"], name: "index_supplier_payment_notices_on_number", unique: true
    t.index ["period_to"], name: "index_supplier_payment_notices_on_period_to"
    t.index ["status"], name: "index_supplier_payment_notices_on_status"
    t.index ["supplier_id", "period_to"], name: "index_payment_notices_on_supplier_and_period_issued", unique: true, where: "(((status)::text = 'issued'::text) AND (supplier_id IS NOT NULL))"
    t.index ["supplier_id"], name: "index_supplier_payment_notices_on_supplier_id"
    t.check_constraint "amount_excluding_tax >= 0 AND tax_amount >= 0", name: "supplier_payment_notices_amounts_non_negative"
    t.check_constraint "amount_including_tax = (amount_excluding_tax + tax_amount)", name: "supplier_payment_notices_amounts_consistent"
    t.check_constraint "closing_day >= 1 AND closing_day <= 31", name: "supplier_payment_notices_closing_day_valid"
    t.check_constraint "period_from <= period_to", name: "supplier_payment_notices_period_valid"
    t.check_constraint "status::text = ANY (ARRAY['issued'::character varying::text, 'cancelled'::character varying::text])", name: "supplier_payment_notices_status_valid"
  end

  create_table "suppliers", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.text "address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "closing_day", default: 31, null: false
    t.index ["code"], name: "index_suppliers_on_code", unique: true
    t.check_constraint "closing_day >= 1 AND closing_day <= 31", name: "suppliers_closing_day_valid"
  end

  create_table "ticket_applications", force: :cascade do |t|
    t.bigint "sales_unit_id", null: false
    t.bigint "customer_id", null: false
    t.bigint "order_id"
    t.string "status", default: "applying", null: false
    t.integer "quantity", null: false
    t.datetime "payment_deadline_at", null: false
    t.datetime "payment_reminded_at"
    t.text "companion_names"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_ticket_applications_on_customer_id"
    t.index ["order_id"], name: "index_ticket_applications_on_order_id", unique: true
    t.index ["sales_unit_id", "customer_id"], name: "index_ticket_applications_on_sales_unit_id_and_customer_id", unique: true
    t.index ["sales_unit_id"], name: "index_ticket_applications_on_sales_unit_id"
    t.index ["status", "payment_deadline_at"], name: "index_ticket_applications_on_status_and_payment_deadline_at"
    t.check_constraint "quantity >= 1 AND quantity <= 4", name: "ticket_applications_quantity_valid"
    t.check_constraint "status::text = ANY (ARRAY['applying'::character varying::text, 'won'::character varying::text, 'lost'::character varying::text, 'paid'::character varying::text, 'expired'::character varying::text])", name: "ticket_applications_status_valid"
  end

  create_table "ticket_issuances", force: :cascade do |t|
    t.bigint "order_line_id", null: false
    t.string "issuance_method", null: false
    t.string "ticket_code", null: false
    t.datetime "issued_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "checked_in_at"
    t.bigint "performance_id"
    t.bigint "seat_id"
    t.index ["order_line_id"], name: "index_ticket_issuances_on_order_line_id"
    t.index ["performance_id", "seat_id"], name: "index_ticket_issuances_on_performance_and_seat", unique: true, where: "(performance_id IS NOT NULL AND seat_id IS NOT NULL)"
    t.index ["performance_id"], name: "index_ticket_issuances_on_performance_id"
    t.index ["seat_id"], name: "index_ticket_issuances_on_seat_id"
    t.index ["ticket_code"], name: "index_ticket_issuances_on_ticket_code", unique: true
    t.check_constraint "(performance_id IS NULL AND seat_id IS NULL) OR (performance_id IS NOT NULL AND seat_id IS NOT NULL)", name: "ticket_issuances_seat_and_performance_present_together"
    t.check_constraint "issuance_method::text = ANY (ARRAY['qr'::character varying::text, 'convenience_store'::character varying::text])", name: "ticket_issuances_method_valid"
  end

  create_table "tours", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_tours_on_code", unique: true
  end

  create_table "truck_calls", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "vehicle_terminal_id"
    t.string "twilio_call_sid", null: false
    t.string "status", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.integer "duration_seconds"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["twilio_call_sid"], name: "index_truck_calls_on_twilio_call_sid", unique: true
    t.index ["user_id"], name: "index_truck_calls_on_user_id"
    t.index ["vehicle_terminal_id"], name: "index_truck_calls_on_vehicle_terminal_id"
  end

  create_table "truck_messages", force: :cascade do |t|
    t.bigint "vehicle_terminal_id", null: false
    t.bigint "driver_session_id"
    t.string "sender_type", null: false
    t.string "sender_name", null: false
    t.string "message_kind", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["driver_session_id"], name: "index_truck_messages_on_driver_session_id"
    t.index ["vehicle_terminal_id", "created_at"], name: "index_truck_messages_on_vehicle_terminal_id_and_created_at"
    t.index ["vehicle_terminal_id"], name: "index_truck_messages_on_vehicle_terminal_id"
  end

  create_table "truck_mileage_entries", force: :cascade do |t|
    t.bigint "truck_id", null: false
    t.date "mileage_date", null: false
    t.string "entry_type", null: false
    t.decimal "distance_km", precision: 12, scale: 3, null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["truck_id", "mileage_date"], name: "index_truck_mileage_entries_on_truck_id_and_mileage_date"
    t.index ["truck_id", "mileage_date"], name: "index_truck_mileage_tracking_once_per_day", unique: true, where: "((entry_type)::text = 'tracking'::text)"
    t.index ["truck_id"], name: "index_truck_mileage_entries_on_truck_id"
    t.index ["truck_id"], name: "index_truck_mileage_initial_once", unique: true, where: "((entry_type)::text = 'initial'::text)"
    t.check_constraint "distance_km >= 0::numeric OR entry_type::text = 'adjustment'::text", name: "truck_mileage_entries_distance"
    t.check_constraint "entry_type::text = ANY (ARRAY['initial'::character varying::text, 'tracking'::character varying::text, 'adjustment'::character varying::text])", name: "truck_mileage_entries_entry_type"
  end

  create_table "truck_purchase_orders", force: :cascade do |t|
    t.bigint "ai_agent_request_id", null: false
    t.bigint "warehouse_id", null: false
    t.string "vehicle_type", null: false
    t.integer "quantity", null: false
    t.date "desired_delivery_on", null: false
    t.text "reason", null: false
    t.string "status", default: "ordered", null: false
    t.datetime "registered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ai_agent_request_id"], name: "index_truck_purchase_orders_on_ai_agent_request_id", unique: true
    t.index ["warehouse_id"], name: "index_truck_purchase_orders_on_warehouse_id"
    t.check_constraint "quantity > 0", name: "truck_purchase_orders_quantity_positive"
    t.check_constraint "status::text = ANY (ARRAY['ordered'::character varying::text, 'registered'::character varying::text])", name: "truck_purchase_orders_status_valid"
  end

  create_table "trucks", force: :cascade do |t|
    t.string "vehicle_number", null: false
    t.string "registration_number", null: false
    t.string "vehicle_type", null: false
    t.decimal "capacity", precision: 10, scale: 2, null: false
    t.bigint "warehouse_id", null: false
    t.string "status", null: false
    t.date "inspection_due_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["inspection_due_on"], name: "index_trucks_on_inspection_due_on"
    t.index ["status"], name: "index_trucks_on_status"
    t.index ["vehicle_number"], name: "index_trucks_on_vehicle_number", unique: true
    t.index ["warehouse_id"], name: "index_trucks_on_warehouse_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "name", null: false
    t.string "password_digest"
    t.bigint "role_id", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "confirmed_at"
    t.string "confirmation_token_digest"
    t.datetime "confirmation_sent_at"
    t.string "confirmation_code_digest"
    t.datetime "confirmation_code_sent_at"
    t.integer "confirmation_code_attempts", default: 0, null: false
    t.integer "confirmation_code_issue_count", default: 0, null: false
    t.integer "confirmation_code_total_attempts", default: 0, null: false
    t.datetime "password_changed_at"
    t.string "confirmation_purpose"
    t.index ["confirmation_token_digest"], name: "index_users_on_confirmation_token_digest", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["role_id"], name: "index_users_on_role_id"
    t.check_constraint "confirmation_purpose IS NULL OR (confirmation_purpose::text = ANY (ARRAY['confirmation'::character varying::text, 'password_reset'::character varying::text]))", name: "users_confirmation_purpose_valid"
  end

  create_table "vehicle_inspection_items", force: :cascade do |t|
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["position"], name: "index_vehicle_inspection_items_on_position"
  end

  create_table "vehicle_inspection_results", force: :cascade do |t|
    t.bigint "vehicle_inspection_id", null: false
    t.bigint "vehicle_inspection_item_id", null: false
    t.string "item_name", null: false
    t.boolean "passed", null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vehicle_inspection_id", "vehicle_inspection_item_id"], name: "index_vehicle_inspection_results_on_inspection_and_item", unique: true
    t.index ["vehicle_inspection_id"], name: "index_vehicle_inspection_results_on_vehicle_inspection_id"
    t.index ["vehicle_inspection_item_id"], name: "index_vehicle_inspection_results_on_vehicle_inspection_item_id"
  end

  create_table "vehicle_inspections", force: :cascade do |t|
    t.bigint "driver_work_session_id", null: false
    t.datetime "checked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["driver_work_session_id"], name: "index_vehicle_inspections_on_driver_work_session_id", unique: true
  end

  create_table "vehicle_terminals", force: :cascade do |t|
    t.string "terminal_code", null: false
    t.string "password_digest", null: false
    t.bigint "truck_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["terminal_code"], name: "index_vehicle_terminals_on_terminal_code", unique: true
    t.index ["truck_id"], name: "index_vehicle_terminals_on_truck_id"
  end

  create_table "venues", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_venues_on_code", unique: true
  end

  create_table "warehouse_areas", force: :cascade do |t|
    t.bigint "warehouse_id", null: false
    t.bigint "area_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["area_id"], name: "index_warehouse_areas_on_area_id"
    t.index ["warehouse_id", "area_id"], name: "index_warehouse_areas_on_warehouse_id_and_area_id", unique: true
    t.index ["warehouse_id"], name: "index_warehouse_areas_on_warehouse_id"
  end

  create_table "warehouses", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_warehouses_on_code", unique: true
  end

  create_table "webhook_deliveries", force: :cascade do |t|
    t.bigint "webhook_id", null: false
    t.string "event", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "subject_label"
    t.string "status", default: "pending", null: false
    t.integer "attempts_count", default: 0, null: false
    t.integer "last_response_code"
    t.text "last_error"
    t.datetime "last_attempted_at"
    t.datetime "next_attempt_at"
    t.datetime "delivered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "dispatch_claimed_at"
    t.index ["created_at"], name: "index_webhook_deliveries_on_created_at"
    t.index ["status", "next_attempt_at"], name: "index_webhook_deliveries_on_status_and_next_attempt_at"
    t.index ["status"], name: "index_webhook_deliveries_on_status"
    t.index ["webhook_id"], name: "index_webhook_deliveries_on_webhook_id"
  end

  create_table "webhook_delivery_attempts", force: :cascade do |t|
    t.bigint "webhook_delivery_id", null: false
    t.integer "attempt_number", null: false
    t.integer "response_code"
    t.text "error_message"
    t.boolean "succeeded", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["webhook_delivery_id", "attempt_number"], name: "index_webhook_attempts_on_delivery_and_number", unique: true
  end

  create_table "webhooks", force: :cascade do |t|
    t.string "name", null: false
    t.string "url", null: false
    t.string "secret", null: false
    t.boolean "enabled", default: true, null: false
    t.jsonb "events", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "ai_agent_requests", "users", column: "decided_by_id"
  add_foreign_key "ai_conversations", "users"
  add_foreign_key "ai_messages", "ai_conversations"
  add_foreign_key "ai_operation_proposals", "ai_messages"
  add_foreign_key "allocations", "order_lines"
  add_foreign_key "allocations", "stocks"
  add_foreign_key "application_choices", "performances", on_delete: :restrict
  add_foreign_key "application_choices", "product_variants", on_delete: :restrict
  add_foreign_key "application_choices", "ticket_applications", on_delete: :cascade
  add_foreign_key "area_components", "areas", on_delete: :cascade
  add_foreign_key "card_payment_histories", "orders"
  add_foreign_key "coupon_customers", "coupons"
  add_foreign_key "coupon_customers", "customers"
  add_foreign_key "customer_mail_campaigns", "batch_runs"
  add_foreign_key "customer_mail_deliveries", "customer_mail_campaigns"
  add_foreign_key "customer_mail_deliveries", "customers"
  add_foreign_key "driver_sessions", "drivers"
  add_foreign_key "driver_sessions", "vehicle_terminals"
  add_foreign_key "driver_work_breaks", "driver_work_sessions", on_delete: :restrict
  add_foreign_key "driver_work_sessions", "drivers", on_delete: :restrict
  add_foreign_key "driver_work_sessions", "vehicle_terminals", on_delete: :restrict
  add_foreign_key "inbound_schedule_lines", "inbound_schedules"
  add_foreign_key "inbound_schedule_lines", "product_variants"
  add_foreign_key "inbound_schedule_lines", "shelves"
  add_foreign_key "inbound_schedules", "suppliers"
  add_foreign_key "inbound_schedules", "warehouses"
  add_foreign_key "inquiries", "orders", on_delete: :nullify
  add_foreign_key "inquiry_messages", "inquiries"
  add_foreign_key "locations", "warehouses"
  add_foreign_key "order_lines", "coupons", on_delete: :nullify
  add_foreign_key "order_lines", "orders"
  add_foreign_key "order_lines", "product_variants"
  add_foreign_key "order_payments", "orders"
  add_foreign_key "orders", "customers"
  add_foreign_key "orders", "warehouses"
  add_foreign_key "packing_insert_setting_items", "packing_insert_settings"
  add_foreign_key "packing_insert_setting_items", "product_registries"
  add_foreign_key "packing_insert_settings", "customers"
  add_foreign_key "packing_insert_settings", "product_plans"
  add_foreign_key "packing_insert_settings", "products"
  add_foreign_key "payment_import_files", "batch_runs"
  add_foreign_key "payment_import_rows", "batch_runs"
  add_foreign_key "payment_import_rows", "payment_import_files"
  add_foreign_key "payment_import_rows", "payment_receipts"
  add_foreign_key "performances", "tours", on_delete: :restrict
  add_foreign_key "performances", "venues", on_delete: :restrict
  add_foreign_key "point_adjustment_requests", "customers"
  add_foreign_key "point_adjustment_requests", "users", column: "approver_id"
  add_foreign_key "point_adjustment_requests", "users", column: "requester_id"
  add_foreign_key "point_expiry_notices", "point_lots"
  add_foreign_key "point_lot_consumptions", "point_lots"
  add_foreign_key "point_lot_consumptions", "point_transactions"
  add_foreign_key "point_lots", "customers"
  add_foreign_key "point_lots", "point_transactions", on_delete: :nullify
  add_foreign_key "point_transactions", "customers"
  add_foreign_key "point_transactions", "orders", on_delete: :nullify
  add_foreign_key "product_plans", "artists"
  add_foreign_key "product_plans", "sales_units", on_delete: :restrict
  add_foreign_key "product_registries", "product_variants", on_delete: :cascade
  add_foreign_key "product_registries", "suppliers", column: "default_supplier_id"
  add_foreign_key "product_variant_coupons", "coupons"
  add_foreign_key "product_variant_coupons", "product_variants"
  add_foreign_key "product_variant_stocks", "product_variants"
  add_foreign_key "product_variant_stocks", "warehouses"
  add_foreign_key "product_variants", "products", on_delete: :cascade
  add_foreign_key "products", "product_plans"
  add_foreign_key "products", "venues"
  add_foreign_key "purchase_order_lines", "product_variants"
  add_foreign_key "purchase_order_lines", "purchase_orders"
  add_foreign_key "purchase_orders", "suppliers"
  add_foreign_key "purchase_orders", "warehouses"
  add_foreign_key "role_permissions", "roles"
  add_foreign_key "sales_records", "customers"
  add_foreign_key "sales_records", "order_lines", on_delete: :nullify
  add_foreign_key "sales_records", "orders", on_delete: :nullify
  add_foreign_key "sales_records", "product_variants", on_delete: :nullify
  add_foreign_key "sales_records", "shipment_returns", on_delete: :cascade
  add_foreign_key "sales_units", "tours", on_delete: :restrict
  add_foreign_key "seats", "venues"
  add_foreign_key "shelves", "locations"
  add_foreign_key "shipment_box_inserts", "orders"
  add_foreign_key "shipment_box_inserts", "product_registries"
  add_foreign_key "shipment_box_inserts", "shipment_boxes"
  add_foreign_key "shipment_box_items", "allocations"
  add_foreign_key "shipment_box_items", "shelves", column: "source_shelf_id"
  add_foreign_key "shipment_box_items", "shipment_boxes"
  add_foreign_key "shipment_boxes", "orders"
  add_foreign_key "shipment_boxes", "packing_runs"
  add_foreign_key "shipment_boxes", "trucks", on_delete: :restrict
  add_foreign_key "shipment_returns", "return_reasons"
  add_foreign_key "shipment_returns", "shipment_boxes"
  add_foreign_key "shortage_simulation_results", "orders", on_delete: :nullify
  add_foreign_key "shortage_simulation_results", "shortage_simulation_runs"
  add_foreign_key "shortage_simulation_runs", "batch_runs"
  add_foreign_key "stock_disposals", "disposal_reasons"
  add_foreign_key "stock_disposals", "stocks"
  add_foreign_key "stock_movements", "product_variants", on_delete: :nullify
  add_foreign_key "stock_movements", "shelves", on_delete: :nullify
  add_foreign_key "stocks", "product_variants"
  add_foreign_key "stocks", "shelves"
  add_foreign_key "stocktaking_lines", "product_variants", on_delete: :nullify
  add_foreign_key "stocktaking_lines", "shelves", on_delete: :nullify
  add_foreign_key "stocktaking_lines", "stocks", on_delete: :nullify
  add_foreign_key "stocktaking_lines", "stocktakings", on_delete: :cascade
  add_foreign_key "stocktakings", "warehouses"
  add_foreign_key "supplier_payment_destinations", "suppliers"
  add_foreign_key "supplier_payment_notice_lines", "purchase_order_lines", on_delete: :nullify
  add_foreign_key "supplier_payment_notice_lines", "purchase_orders", on_delete: :nullify
  add_foreign_key "supplier_payment_notice_lines", "supplier_payment_notices", on_delete: :cascade
  add_foreign_key "supplier_payment_notices", "suppliers", on_delete: :nullify
  add_foreign_key "ticket_applications", "customers", on_delete: :restrict
  add_foreign_key "ticket_applications", "orders", on_delete: :restrict
  add_foreign_key "ticket_applications", "sales_units", on_delete: :restrict
  add_foreign_key "ticket_issuances", "order_lines", on_delete: :cascade
  add_foreign_key "ticket_issuances", "performances"
  add_foreign_key "ticket_issuances", "seats"
  add_foreign_key "truck_calls", "users", on_delete: :nullify
  add_foreign_key "truck_calls", "vehicle_terminals", on_delete: :nullify
  add_foreign_key "truck_messages", "driver_sessions", on_delete: :nullify
  add_foreign_key "truck_messages", "vehicle_terminals"
  add_foreign_key "truck_mileage_entries", "trucks", on_delete: :restrict
  add_foreign_key "truck_purchase_orders", "ai_agent_requests"
  add_foreign_key "truck_purchase_orders", "warehouses", on_delete: :restrict
  add_foreign_key "trucks", "warehouses", on_delete: :restrict
  add_foreign_key "users", "roles"
  add_foreign_key "vehicle_inspection_results", "vehicle_inspection_items", on_delete: :restrict
  add_foreign_key "vehicle_inspection_results", "vehicle_inspections", on_delete: :restrict
  add_foreign_key "vehicle_inspections", "driver_work_sessions", on_delete: :restrict
  add_foreign_key "vehicle_terminals", "trucks"
  add_foreign_key "warehouse_areas", "areas", on_delete: :restrict
  add_foreign_key "warehouse_areas", "warehouses", on_delete: :cascade
  add_foreign_key "webhook_deliveries", "webhooks"
  add_foreign_key "webhook_delivery_attempts", "webhook_deliveries"
end
