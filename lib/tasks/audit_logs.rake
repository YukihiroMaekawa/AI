# frozen_string_literal: true

namespace :audit_logs do
  desc "監査ログ外部保存用の DynamoDB テーブル（GSI含む）を作成する（ローカルの DynamoDB Local 用）"
  task create_dynamodb_table: :environment do
    AuditLogs::DynamodbClient.new.create_table!
    puts "DynamoDB テーブル #{ENV['AUDIT_LOG_DYNAMODB_TABLE']} を用意しました"
  end
end
