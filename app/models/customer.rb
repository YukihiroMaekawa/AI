# frozen_string_literal: true

# 顧客マスター。注文は顧客コードで必須参照し、ポイント残高は
# 注文登録時の利用・キャンセル時の返還・出荷完了時の付与・返品時の
# 付与取消と、承認済みの手動増減申請で増減する。付与取消で残高が
# 不足した分は point_revocation_debt（未回収分）に残し、残高は
# マイナスにせず将来の付与・返還・手動追加から相殺する。
# 残高の増減は Customers::CustomerPoints が台帳（PointTransaction）とセットで行い、
# マスターの編集フォーム・APIからは直接変更できない。
class Customer < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  # 個人情報は監査ログの変更前後の値に含めない
  audit_excluded_attributes %i[name address phone email]

  # 注文フォームの選択肢では残高も分かるよう、ラベルに残高を含める
  self.options_label_method = :label_with_points

  has_many :orders, dependent: :restrict_with_error
  has_many :ticket_applications, dependent: :restrict_with_error
  has_many :packing_insert_settings, dependent: :restrict_with_error
  # 問い合わせは注文番号で紐付くため、顧客の問い合わせは注文経由で辿る
  has_many :inquiries, through: :orders
  has_many :point_transactions, -> { order(created_at: :desc, id: :desc) },
           dependent: :restrict_with_error, inverse_of: :customer
  has_many :point_adjustment_requests, dependent: :restrict_with_error, inverse_of: :customer
  # ポイントの付与単位（有効期限ロット）。残高はこの残り合計と一致する
  has_many :point_lots, dependent: :restrict_with_error, inverse_of: :customer
  has_many :customer_mail_deliveries, dependent: :restrict_with_error,
           inverse_of: :customer
  # 売上データ（顧客別集計の軸のため、売上がある顧客は削除できない）
  has_many :sales_records, dependent: :restrict_with_error, inverse_of: :customer
  # 対象顧客として選択されたクーポン（削除時は紐付けだけ外す）
  has_many :coupon_customers, dependent: :destroy, inverse_of: :customer

  # 顧客詳細に表示する履歴の件数（全件は注文一覧・問い合わせ一覧で確認する）
  RECENT_ORDERS_LIMIT = 20
  RECENT_INQUIRIES_LIMIT = 10

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :point_balance, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :point_revocation_debt,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def label
    "#{code} #{name}"
  end

  def label_with_points
    "#{label}（ポイント残高 #{point_balance}pt）"
  end

  # ランク情報（判定は Customers::CustomerRank が正）。累計購入金額・ランク・還元率
  def rank_info
    Customers::CustomerRank.info_for(self)
  end

  def rank
    rank_info[:rank]
  end

  def cumulative_purchase_amount
    rank_info[:cumulative_purchase_amount]
  end

  # 期限が近い（30日以内）ポイントの合計と最短の有効期限日。
  # 顧客詳細の注意表示用で、判定は PointLot のスコープが正
  def expiring_soon_points
    point_lots.expiring_soon.sum(:remaining_points)
  end

  def nearest_point_expires_on
    point_lots.available.minimum(:expires_on)
  end

  # 顧客詳細の注文履歴（新しい順、直近分のみ）
  def recent_orders
    orders.includes(order_lines: { product_variant: :product })
          .order(created_at: :desc, id: :desc)
          .limit(RECENT_ORDERS_LIMIT)
  end

  # 顧客詳細の問い合わせ履歴（最終更新の新しい順、直近分のみ）
  def recent_inquiries
    inquiries.includes(:order, :inquiry_messages)
             .order("inquiries.updated_at DESC", "inquiries.id DESC")
             .limit(RECENT_INQUIRIES_LIMIT)
  end

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name].freeze

  # 顧客マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  private

  def ensure_not_referenced
    errors.add(:base, "注文が存在する顧客は削除できません") if orders.exists?
    if point_transactions.exists? || point_lots.exists?
      errors.add(:base, "ポイント履歴が存在する顧客は削除できません")
    end
    if customer_mail_deliveries.exists?
      errors.add(:base, "メール送信履歴が存在する顧客は削除できません")
    end
    if sales_records.exists?
      errors.add(:base, "売上データが存在する顧客は削除できません")
    end
    throw(:abort) if errors[:base].any?
  end
end
