source "https://rubygems.org"

ruby file: ".ruby-version"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
# csv は Ruby 3.4 で default gem から外れたため、CSV の読み書きに必要
gem "csv"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"
gem "twilio-ruby", "~> 7.14"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
# 本番 Dockerfile の CMD（bin/thrust）で使うため残す
gem "thruster", require: false

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false

  # RSpec testing framework [https://rspec.info/]
  gem "rspec-rails", "~> 8.0"
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # 顧客メール通知の送信内容をブラウザで確認する（本番SMTPは未設定）
  gem "letter_opener", ">= 1.10"
end

group :test do
  # Test coverage measurement (report only; not a CI gate)
  gem "simplecov", require: false

  # Extract text from generated PDFs to verify delivery slip contents
  gem "pdf-reader"
end

gem "inertia_rails", ">= 3.24"
gem "vite_rails", ">= 3.11"

gem "prawn", ">= 2.4"
gem "rqrcode", ">= 3.2"

gem "good_job", ">= 4.24"

# Action Cable の Redis アダプタ用（バッチ進捗のリアルタイム配信）
gem "redis", ">= 5.0"

# 商品画像（Active Storage）の本番保存先 GCS 用
gem "google-cloud-storage", ">= 1.63"

# 監査ログの DynamoDB 外部保存用 AWS SDK
gem "aws-sdk-dynamodb", ">= 1.190"
