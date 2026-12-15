# frozen_string_literal: true

# 認証リンク・確認コードの判定（User の責務のうち認証まわり）。
# リンク＋コードの仕組みはアカウント認証（未認証→有効化）と
# パスワード再設定（認証済み本人の変更）で共用し、用途は
# confirmation_purpose で区別する。期限・上限の定数は参照が多いため
# User 本体に置き、ここは判定だけを持つ。
module UserConfirmation
  extend ActiveSupport::Concern

  class_methods do
    # 認証トークン（平文）からユーザーを引く。DBにはダイジェストだけを持つ。
    # 用途（アカウント認証／パスワード再設定）ごとの状態判定は
    # confirmation_link_valid? が行う
    def find_by_confirmation_token(token)
      return nil if token.blank?

      find_by(confirmation_token_digest: digest(token.to_s))
    end

    def digest(value)
      Digest::SHA256.hexdigest(value)
    end
  end

  def confirmed?
    confirmed_at.present?
  end

  # 認証リンクが有効（発行済みで期限内、用途に合う状態）かどうか。
  # アカウント認証は未認証のときだけ、パスワード再設定は有効かつ
  # 認証済みのときだけ使える（無効化されたら発行済みリンクも使えない）
  def confirmation_link_valid?(now = Time.current)
    return false unless User::CONFIRMATION_PURPOSES.include?(confirmation_purpose)
    return false unless confirmation_token_digest.present? && confirmation_sent_at.present?
    return false unless confirmation_sent_at > now - User::CONFIRMATION_TOKEN_TTL

    password_reset_link? ? (active? && confirmed?) : !confirmed?
  end

  # 発行中のリンクがパスワード再設定用かどうか
  def password_reset_link?
    confirmation_purpose == "password_reset"
  end

  # 発行済みの確認コードがまだ使える状態かどうか
  def confirmation_code_valid?(now = Time.current)
    confirmation_code_digest.present? && confirmation_code_sent_at.present? &&
      confirmation_code_sent_at > now - User::CONFIRMATION_CODE_TTL &&
      confirmation_code_attempts < User::CONFIRMATION_CODE_MAX_ATTEMPTS &&
      confirmation_code_total_attempts < User::CONFIRMATION_CODE_MAX_TOTAL_ATTEMPTS
  end
end
