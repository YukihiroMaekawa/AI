# frozen_string_literal: true

# ログインユーザー。ログインIDはメールアドレス。
# 管理者が登録した直後は未認証（confirmed_at なし・パスワードなし）で
# ログインできず、認証リンク（有効期限1時間）と6桁確認コード
# （制限時間60秒）を経て本人がパスワードを設定して初めて有効化される。
# パスワードは has_secure_password（bcrypt）でハッシュ化して保存し、
# 平文は持たない。画面アクセス可否はロールで決まる。
# 最後の有効な管理者は削除・無効化・ロール変更できない（締め出し防止）。
class User < ApplicationRecord
  include AuditLoggable

  # 認証リンク・確認コードの期限と失敗上限（正はここ）
  CONFIRMATION_TOKEN_TTL = 1.hour
  CONFIRMATION_CODE_TTL = 60.seconds
  CONFIRMATION_CODE_MAX_ATTEMPTS = 5
  # 再送のクールダウンと、リンク1件あたりの発行・失敗の上限。
  # 失敗回数は再送でリセットせず、リンク単位で累積する
  CONFIRMATION_CODE_RESEND_COOLDOWN = 30.seconds
  CONFIRMATION_CODE_MAX_ISSUES = 5
  CONFIRMATION_CODE_MAX_TOTAL_ATTEMPTS = 15

  # 未認証ユーザーはパスワードを持たないため、必須検証は自前で行う
  has_secure_password validations: false

  # 認証まわりのダイジェスト・発行時刻・失敗回数は監査ログに残さない
  # （発行・完了・失敗の操作自体は明示的に記録する）
  audit_excluded_attributes %i[confirmation_token_digest confirmation_sent_at
                               confirmation_code_digest confirmation_code_sent_at
                               confirmation_code_attempts confirmation_code_issue_count
                               confirmation_code_total_attempts]

  belongs_to :role
  has_many :ai_conversations, dependent: :destroy

  before_validation :normalize_email

  validates :email, presence: true, uniqueness: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP,
                              message: "はメールアドレスの形式で入力してください" }
  validates :name, presence: true
  validates :password, presence: true, if: -> { confirmed? && password_digest.blank? }
  validates :password, length: { maximum: 72 }, allow_blank: true
  validate :password_confirmation_matches
  validate :keep_at_least_one_admin, on: :update

  before_destroy :ensure_not_last_admin, prepend: true

  scope :ordered, -> { order(:email) }
  scope :active, -> { where(active: true) }
  scope :confirmed, -> { where.not(confirmed_at: nil) }

  FILTER_KEYS = %i[email name].freeze

  def self.search(email: nil, name: nil)
    scope = ordered.includes(:role)
    scope = scope.where("email ILIKE ?", "%#{email}%") if email.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  # ログイン認証。存在しない・無効・未認証・パスワード不一致はすべて nil
  # （理由を区別して返さない）。
  def self.authenticate(email, password)
    user = active.confirmed.includes(:role).find_by(email: normalize_email(email))
    return nil unless user&.password_digest.present?

    user.authenticate(password.to_s) || nil
  end

  def self.normalize_email(email)
    email.to_s.strip.downcase
  end

  # 認証トークン（平文）から未認証ユーザーを引く。DBにはダイジェストだけを持つ
  def self.find_by_confirmation_token(token)
    return nil if token.blank?

    where(confirmed_at: nil).find_by(confirmation_token_digest: digest(token.to_s))
  end

  def self.digest(value)
    Digest::SHA256.hexdigest(value)
  end

  # セッションから現在のユーザーを引く（ロール込みで1クエリ）。
  # 全画面リクエストで通るため、ユーザーとロールを分けて引かない
  def self.find_for_session(id)
    user = active.confirmed.joins(:role)
                 .select("users.*, roles.name AS session_role_name, roles.admin AS session_role_admin")
                 .find_by(id: id)
    return nil unless user

    role = Role.new(id: user.role_id, name: user.session_role_name, admin: user.session_role_admin)
    user.association(:role).target = role
    user
  end

  def admin?
    role.admin?
  end

  def confirmed?
    confirmed_at.present?
  end

  # 認証リンクが有効（発行済みで期限内）かどうか
  def confirmation_link_valid?(now = Time.current)
    !confirmed? && confirmation_token_digest.present? &&
      confirmation_sent_at.present? && confirmation_sent_at > now - CONFIRMATION_TOKEN_TTL
  end

  # 発行済みの確認コードがまだ使える状態かどうか
  def confirmation_code_valid?(now = Time.current)
    confirmation_code_digest.present? && confirmation_code_sent_at.present? &&
      confirmation_code_sent_at > now - CONFIRMATION_CODE_TTL &&
      confirmation_code_attempts < CONFIRMATION_CODE_MAX_ATTEMPTS &&
      confirmation_code_total_attempts < CONFIRMATION_CODE_MAX_TOTAL_ATTEMPTS
  end

  def can_access?(screen_key)
    active? && confirmed? && role.can_access?(screen_key)
  end

  def screen_keys
    active? && confirmed? ? role.screen_keys : []
  end

  # 監査ログ等に残す表示名
  def label
    "#{name}（#{email}）"
  end

  private

  def normalize_email
    self.email = self.class.normalize_email(email) if email.present?
  end

  def password_confirmation_matches
    return if password.blank? || password_confirmation.blank?
    return if password == password_confirmation

    errors.add(:password_confirmation, "がパスワードと一致しません")
  end

  # ログインできる（有効かつ認証済み）管理者かどうか
  def loginable_admin?
    admin? && active? && confirmed?
  end

  def other_loginable_admin_exists?
    User.active.confirmed.joins(:role).where(roles: { admin: true }).where.not(id: id).exists?
  end

  def last_active_admin?
    loginable_admin? && !other_loginable_admin_exists?
  end

  def keep_at_least_one_admin
    # 変更前が「ログインできる管理者」で、他にログインできる管理者が
    # いない場合に、無効化・管理者ロール以外への変更を止める
    was_loginable_admin = active_was && confirmed_at_was.present? &&
                          Role.find_by(id: role_id_was)&.admin?
    return unless was_loginable_admin
    return if other_loginable_admin_exists?
    return if active? && role.admin?

    errors.add(:base, "最後の管理者は無効化・ロール変更できません")
  end

  def ensure_not_last_admin
    return unless last_active_admin?

    errors.add(:base, "最後の管理者は削除できません")
    throw(:abort)
  end
end
