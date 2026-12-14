# frozen_string_literal: true

require "rails_helper"

# E2E シード（e2e/seed.rb）の削除リストが全テーブルを網羅していることを担保する。
# 削除漏れがあると FK 違反にならないテーブル（Active Storage・GoodJob 補助等）の
# 孤児が蓄積し、E2E の前提が静かに崩れる。テーブルを追加したら seed.rb への
# 削除追加も必須（この spec が強制する）。
RSpec.describe "e2e seed deletion coverage" do
  # Rails 内部テーブルは削除対象外
  def internal_tables
    %w[schema_migrations ar_internal_metadata]
  end

  def seed_deleted_tables
    seed = File.read(Rails.root.join("e2e/seed.rb"))
    seed.scan(/^([A-Z][\w:]*)\.delete_all$/).flatten.map { |name|
      name.constantize.table_name
    }
  end

  it "deletes every table in the database" do
    tables = ActiveRecord::Base.connection.tables - internal_tables
    missing = tables - seed_deleted_tables
    expect(missing).to be_empty,
           "e2e/seed.rb の削除リストに無いテーブル: #{missing.join(', ')}"
  end

  it "has no stale entries for dropped tables" do
    stale = seed_deleted_tables - ActiveRecord::Base.connection.tables
    expect(stale).to be_empty
  end
end
