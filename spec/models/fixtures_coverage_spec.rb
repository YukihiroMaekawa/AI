# frozen_string_literal: true

require "rails_helper"

# 全テーブルに fixtures ファイルがあることを担保する。
# global_fixtures = :all では fixtures のあるテーブルだけが初期化されるため、
# ファイルが無いテーブルは E2E 実行時の残存行が RSpec へ混ざる。
# データが不要なテーブルは空 fixtures（{}）を置く。テーブルを追加したら
# fixtures ファイルの追加も必須（この spec が強制する）。
RSpec.describe "fixtures coverage" do
  # Rails 内部テーブルは fixtures 対象外
  def internal_tables
    %w[schema_migrations ar_internal_metadata]
  end

  def fixture_tables
    Dir[Rails.root.join("spec/fixtures/*.yml")].map { |path| File.basename(path, ".yml") }
  end

  it "has a fixtures file for every table in the database" do
    tables = ActiveRecord::Base.connection.tables - internal_tables
    missing = tables - fixture_tables
    expect(missing).to be_empty,
           "spec/fixtures にファイルが無いテーブル: #{missing.join(', ')}"
  end

  it "has no stale fixtures files for dropped tables" do
    stale = fixture_tables - ActiveRecord::Base.connection.tables
    expect(stale).to be_empty,
           "存在しないテーブルの fixtures ファイル: #{stale.join(', ')}"
  end
end
