# frozen_string_literal: true

# ログインユーザー。パスワードは has_secure_password（bcrypt）で
# ハッシュ化して保存し、平文は持たない。画面アクセス可否はロールで決まる。
# 最後の有効な管理者は削除・無効化・ロール変更できない（締め出し防止）。
class User < ApplicationRecord
  include AuditLoggable

  has_secure_password

  belongs_to :role
  has_many :ai_conversations, dependent: :destroy

  validates :login_id, presence: true, uniqueness: true,
                       format: { with: /\A[a-zA-Z0-9_.\-]+\z/,
                                 message: "は半角英数字と _ . - だけ使えます" }
  validates :name, presence: true
  validate :keep_at_least_one_admin, on: :update

  before_destroy :ensure_not_last_admin, prepend: true

  scope :ordered, -> { order(:login_id) }
  scope :active, -> { where(active: true) }

  FILTER_KEYS = %i[login_id name].freeze

  def self.search(login_id: nil, name: nil)
    scope = ordered.includes(:role)
    scope = scope.where("login_id ILIKE ?", "%#{login_id}%") if login_id.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  # ログイン認証。存在しない・無効・パスワード不一致はすべて nil
  # （理由を区別して返さない）。
  def self.authenticate(login_id, password)
    user = active.includes(:role).find_by(login_id: login_id.to_s.strip)
    return nil unless user

    user.authenticate(password.to_s) || nil
  end

  # セッションから現在のユーザーを引く（ロール込みで1クエリ）。
  # 全画面リクエストで通るため、ユーザーとロールを分けて引かない
  def self.find_for_session(id)
    user = active.joins(:role)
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

  def can_access?(screen_key)
    active? && role.can_access?(screen_key)
  end

  def screen_keys
    active? ? role.screen_keys : []
  end

  # 監査ログ等に残す表示名
  def label
    "#{name}（#{login_id}）"
  end

  private

  def last_active_admin?
    admin? && active? &&
      User.active.joins(:role).where(roles: { admin: true }).where.not(id: id).none?
  end

  def keep_at_least_one_admin
    # 変更前が「有効な管理者」で、他に有効な管理者がいない場合に、
    # 無効化・管理者ロール以外への変更を止める
    was_active_admin = active_was && Role.find_by(id: role_id_was)&.admin?
    return unless was_active_admin
    return if User.active.joins(:role).where(roles: { admin: true }).where.not(id: id).exists?
    return if active? && role.admin?

    errors.add(:base, "最後の管理者は無効化・ロール変更できません")
  end

  def ensure_not_last_admin
    return unless last_active_admin?

    errors.add(:base, "最後の管理者は削除できません")
    throw(:abort)
  end
end
