# frozen_string_literal: true

# ログインユーザー。ログインIDはメールアドレス。
# 管理者が登録した直後は未認証（confirmed_at なし・パスワードなし）で
# ログインできず、認証リンク（有効期限1時間）と6桁確認コード
# （制限時間60秒）を経て本人がパスワードを設定して初めて有効化される。
# 同じリンク＋コードの仕組みを、認証済み本人のパスワード再設定
# （プロフィール画面から申請）でも共用し、用途は confirmation_purpose
# （confirmation / password_reset）で区別する。
# パスワードは has_secure_password（bcrypt）でハッシュ化して保存し、
# 平文は持たない。画面アクセス可否はロールで決まる。
# 最後の有効な管理者は削除・無効化・ロール変更できない（締め出し防止）。
class User < ApplicationRecord
  include AuditLoggable
  include UserConfirmation
  include UserLastAdminGuard

  # 認証リンク・確認コードの期限と失敗上限（正はここ）
  CONFIRMATION_TOKEN_TTL = 1.hour
  CONFIRMATION_CODE_TTL = 60.seconds
  CONFIRMATION_CODE_MAX_ATTEMPTS = 5
  # 再送のクールダウンと、リンク1件あたりの発行・失敗の上限。
  # 失敗回数は再送でリセットせず、リンク単位で累積する
  CONFIRMATION_CODE_RESEND_COOLDOWN = 30.seconds
  CONFIRMATION_CODE_MAX_ISSUES = 5
  CONFIRMATION_CODE_MAX_TOTAL_ATTEMPTS = 15
  # リンクの用途。アカウント認証（未認証→有効化）とパスワード再設定
  # （認証済み本人の変更）で、発行条件と完了時の扱いが変わる
  CONFIRMATION_PURPOSES = %w[confirmation password_reset].freeze

  # 存在しないメールアドレスでも bcrypt 照合と同じ時間をかけるための
  # ダミーダイジェスト（応答時間から登録有無を判定させない）。
  # 実在のパスワードとは無関係の固定値で、秘密情報ではない
  DUMMY_PASSWORD_DIGEST = "$2a$12$kzXwiE51aphRLIIAyt8mm.FHKuHuxFLoqvHNCQFVx/TPd1Ios7S1y"

  # 未認証ユーザーはパスワードを持たないため、必須検証は自前で行う
  has_secure_password validations: false

  # 認証まわりのダイジェスト・発行時刻・失敗回数は監査ログに残さない
  # （発行・完了・失敗の操作自体は明示的に記録する）
  audit_excluded_attributes %i[confirmation_token_digest confirmation_sent_at
                               confirmation_code_digest confirmation_code_sent_at
                               confirmation_code_attempts confirmation_code_issue_count
                               confirmation_code_total_attempts confirmation_purpose]

  belongs_to :role
  has_many :ai_conversations, dependent: :destroy
  has_many :requested_point_adjustment_requests, class_name: "PointAdjustmentRequest",
                                                 foreign_key: :requester_id,
                                                 dependent: :restrict_with_error
  has_many :assigned_point_adjustment_requests, class_name: "PointAdjustmentRequest",
                                                foreign_key: :approver_id,
                                                dependent: :restrict_with_error

  before_validation :normalize_email
  # パスワード変更時刻を記録する（変更前にログインしたセッションの失効判定用）
  before_save :stamp_password_changed_at, if: -> { will_save_change_to_password_digest? }

  validates :email, presence: true, uniqueness: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP,
                              message: "はメールアドレスの形式で入力してください" }
  validates :name, presence: true
  validates :confirmation_purpose, inclusion: { in: CONFIRMATION_PURPOSES }, allow_nil: true
  validates :password, presence: true, if: -> { confirmed? && password_digest.blank? }
  validates :password, length: { maximum: 72 }, allow_blank: true
  validate :password_confirmation_matches

  # 無効化・パスワード変更・削除では、接続中の Action Cable も切る。
  # 画面セッションは次回リクエストで失効するが、接続済みのままでは
  # リアルタイム配信を受け続けられてしまうため。コミット後に切るのは、
  # ロールバックした変更で接続だけ切らないため
  # after_commit では saved_change_to_* が消えているため previous_changes で見る。
  # 同じフィルタ名のコールバックは後勝ちで上書きされるため、削除も含めて1つに寄せる
  after_commit :disconnect_cable_connections,
               if: lambda {
                     destroyed? ||
                       (!previously_new_record? &&
                         (previous_changes["active"] == [ true, false ] ||
                           previous_changes.key?("password_digest")))
                   }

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
  # （理由を区別して返さない）。対象ユーザーがいない場合もダミーの
  # bcrypt 照合を行い、応答時間から登録有無を判定できないようにする
  def self.authenticate(email, password)
    user = active.confirmed.includes(:role).find_by(email: normalize_email(email))
    unless user&.password_digest.present?
      BCrypt::Password.new(DUMMY_PASSWORD_DIGEST).is_password?(password.to_s)
      return nil
    end

    user.authenticate(password.to_s) || nil
  end

  def self.normalize_email(email)
    email.to_s.strip.downcase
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

  # セッション失効判定用のパスワード変更時刻（マイクロ秒の整数）。
  # 浮動小数点だとクッキーのJSON化で丸められ、誤判定するため整数で持つ
  def password_stamp
    (password_changed_at.to_f * 1_000_000).round
  end

  def admin?
    role.admin?
  end

  def can_access?(screen_key)
    can?(screen_key, "read")
  end

  # 画面の操作（参照・追加・編集・削除）ができるかどうか
  def can?(screen_key, operation)
    active? && confirmed? && role.can?(screen_key, operation)
  end

  def screen_keys
    active? && confirmed? ? role.screen_keys : []
  end

  # 画面キー → 操作キー → 可否（フロントのボタン表示判定に渡す）
  def permissions
    active? && confirmed? ? role.permissions : {}
  end

  # 監査ログ等に残す表示名
  def label
    "#{name}（#{email}）"
  end

  private

  def disconnect_cable_connections
    Users::DisconnectCableConnections.call(self)
  end

  def stamp_password_changed_at
    self.password_changed_at = password_digest.present? ? Time.current : nil
  end

  def normalize_email
    self.email = self.class.normalize_email(email) if email.present?
  end

  def password_confirmation_matches
    return if password.blank? || password_confirmation.blank?
    return if password == password_confirmation

    errors.add(:password_confirmation, "がパスワードと一致しません")
  end
end
