# frozen_string_literal: true

require "base64"

class AuditLogs::DynamodbSearch
  class Error < StandardError; end

  def self.call(client:, feature: nil, user_id: nil, date_from: nil, date_to: nil, cursor: nil)
    new(client, feature, user_id, date_from, date_to, cursor).call
  end

  def initialize(client, feature, user_id, date_from, date_to, cursor)
    @client = client
    @feature = feature.presence
    @user_id = user_id.presence
    @date_from = date_from
    @date_to = date_to
    @cursor = cursor
  end

  def call
    raise Error, "機能または操作ユーザーIDを指定してください" if @feature.blank? && @user_id.blank?
    raise Error, "機能と操作ユーザーIDは同時に指定できません" if @feature.present? && @user_id.present?
    raise Error, "機能を選択してください" if @feature.present? && !AuditLog::FEATURES.key?(@feature)
    raise Error, "操作ユーザーIDが正しくありません" if @user_id.present? && !@user_id.match?(/\A[1-9]\d{0,17}\z/)

    response = @client.query(
      feature: @feature,
      user_id: @user_id,
      date_from: @date_from,
      date_to: @date_to,
      cursor: decoded_cursor
    )
    {
      logs: response.items.map { |item| audit_log(item) },
      next_cursor: encoded_cursor(response.last_evaluated_key)
    }
  end

  private

  def decoded_cursor
    return if @cursor.blank?

    key = JSON.parse(Base64.urlsafe_decode64(@cursor))
    expected_partition = @feature || @user_id.to_i
    partition_key = @feature.present? ? "feature" : "user_id"
    raise Error, "ページ指定が正しくありません" unless key.is_a?(Hash)
    raise Error, "ページ指定が正しくありません" unless key[partition_key].to_s == expected_partition.to_s
    raise Error, "ページ指定が正しくありません" unless key["created_at"].is_a?(String)

    key
  rescue ArgumentError, JSON::ParserError
    raise Error, "ページ指定が正しくありません"
  end

  def encoded_cursor(key)
    return if key.blank?

    Base64.urlsafe_encode64(JSON.generate(key), padding: false)
  end

  def audit_log(item)
    item = item.stringify_keys
    created_at = item.fetch("created_at").split("#", 2).first
    AuditLog.new(item.except("created_at", "audit_log_id").merge(
      "id" => item.fetch("audit_log_id"), "created_at" => created_at
    ))
  end
end
