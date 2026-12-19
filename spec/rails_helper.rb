# frozen_string_literal: true

require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
# Docker Compose の web は DynamoDB Local 用の環境変数を持つ。テストは外部保存を既定で無効にする
%w[AUDIT_LOG_DYNAMODB_TABLE AUDIT_LOG_DYNAMODB_REGION AUDIT_LOG_DYNAMODB_ENDPOINT].each { |name| ENV.delete(name) }
require_relative "../config/environment"
# Prevent database truncation if the environment is production
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"

# Requires supporting ruby files with custom matchers and macros, etc, in
# spec/support/ and its subdirectories. Files matching `spec/**/*_spec.rb` are
# run as spec files by default. This means that files in spec/support that end
# in _spec.rb will both be required and run as specs, causing the specs to be
# run twice. It is recommended that you do not name files matching this glob to
# end with _spec.rb. You can configure this pattern with the --pattern
# option on the command line or in ~/.rspec, .rspec or `.rspec-local`.
#
# The following line is provided for convenience purposes. It has the downside
# of inhibiting the startup time by loading all of the support files in the
# spec directory. Given this file makes up the majority of the boot time for
# larger apps, it is recommended that you do not remove this line.
Dir[Rails.root.join("spec/support/**/*.rb")].sort.each { |f| require f }

# Checks for pending migrations and applies them before tests are run.
# If you are not using ActiveRecord, you can remove these lines.
begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  # Remove this line if you're not using ActiveRecord or ActiveRecord fixtures
  config.fixture_paths = [
    Rails.root.join("spec/fixtures")
  ]

  # Load all fixtures in spec/fixtures/*.yml for all specs in alphabetical order.
  config.global_fixtures = :all

  # If you're not using ActiveRecord, or you'd prefer not to run each of your
  # examples within a transaction, remove the following line or assign false
  # instead of true.
  config.use_transactional_fixtures = true

  # travel_to / travel_back を全スペックで使えるようにする
  config.include ActiveSupport::Testing::TimeHelpers

  # テスト用データ作成ヘルパー（旧 test_helper の自作ヘルパー）
  config.include TestDataHelpers

  # Inertia props の構造検証ヘルパー（リクエストスペック専用）
  config.include InertiaProps, type: :request

  # You can uncomment this line to turn off ActiveRecord support entirely.
  # config.use_active_record = false

  # RSpec Rails uses metadata to mix in different behaviours to your tests,
  # for example enabling you to call `get` and `post` in request specs. For
  # full details, see https://rspec.info/features/6-0/rspec-rails
  #
  # The different available types are documented in the features, such as in
  # https://rspec.info/features/6-0/rspec-rails
  config.infer_spec_type_from_file_location!

  # Filter lines from Rails gems in backtraces.
  config.filter_rails_from_backtrace!
  # arbitrary gems may also be filtered via:
  # config.filter_gems_from_backtrace "activerecord", "actionpack"
end
