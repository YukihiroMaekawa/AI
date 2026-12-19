# frozen_string_literal: true

# 問い合わせ。受け付けは画面登録のみ（API・外部フォームなし）。
# ステータスは未対応→対応中→完了の順に進み、対応中から未対応へ、
# 完了から対応中へ戻すこともできる。やり取りは InquiryMessage に
# チャット形式で積み上げる。関連注文は任意で、画面では注文番号で
# 紐付ける（存在しない注文番号はエラー）。
# 監査ログには操作の事実だけを残し、件名・氏名・連絡先は
# 変更前後の値に含めない（AiConversation と同じ扱い）。
class Inquiry < ApplicationRecord
  include LabeledOptions
  include AuditLoggable
  include HasLabels

  audit_excluded_attributes %i[subject customer_name customer_contact]

  has_label :status
  has_label :category

  belongs_to :order, optional: true
  has_many :inquiry_messages, -> { order(:id) }, dependent: :destroy, inverse_of: :inquiry

  STATUSES = {
    "unhandled" => "未対応",
    "in_progress" => "対応中",
    "completed" => "完了"
  }.freeze

  CATEGORIES = {
    "delivery" => "配送について",
    "product" => "商品について",
    "return_exchange" => "返品・交換",
    "other" => "その他"
  }.freeze

  enum :status, { unhandled: "unhandled", in_progress: "in_progress",
                  completed: "completed" }, validate: true
  enum :category, { delivery: "delivery", product: "product",
                    return_exchange: "return_exchange", other: "other" },
       validate: true, prefix: true

  validates :subject, presence: true
  validates :customer_name, presence: true

  # 画面フォームの関連注文番号（注文IDではなく注文番号で受け取る）。
  # 未指定なら紐付けなし、指定されて存在しなければエラーにする
  attr_writer :related_order_number

  before_validation :resolve_related_order

  def related_order_number
    @related_order_number.nil? ? order&.order_number : @related_order_number
  end

  # 状態遷移の可否（画面のボタン表示と遷移メソッドのガードで共用する）
  def startable?
    unhandled?
  end

  def completable?
    in_progress?
  end

  # 対応中→未対応へ戻せるか
  def returnable_to_unhandled?
    in_progress?
  end

  # 完了→対応中へ再開できるか
  def reopenable?
    completed?
  end

  # 未対応→対応中
  def start!
    transition_to!("in_progress", startable?, "未対応の問い合わせだけ対応中へ進められます")
  end

  # 対応中→完了。対応時間の集計に使う完了日時をここで記録する
  def complete!
    transition_to!("completed", completable?, "対応中の問い合わせだけ完了にできます",
                   completed_at: Time.current)
  end

  # 対応中→未対応
  def mark_unhandled!
    transition_to!("unhandled", returnable_to_unhandled?,
                   "対応中の問い合わせだけ未対応へ戻せます", completed_at: nil)
  end

  # 完了→対応中（再開）。完了日時は消し、再度完了したときに記録し直す
  def reopen!
    transition_to!("in_progress", reopenable?, "完了した問い合わせだけ再開できます",
                   completed_at: nil)
  end

  # 一覧の並び順（未対応→対応中→完了の順に、同じステータスでは
  # 最終更新の新しい順）。判定はサーバー側が正
  STATUS_ORDER_SQL = "CASE inquiries.status WHEN 'unhandled' THEN 0 " \
                     "WHEN 'in_progress' THEN 1 ELSE 2 END"

  scope :in_list_order, -> { order(Arel.sql(STATUS_ORDER_SQL), updated_at: :desc, id: :desc) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[keyword status category].freeze

  # 問い合わせ一覧の絞り込み（いずれも任意、キーワードは件名・氏名・
  # 連絡先・関連注文番号への部分一致）
  def self.filtered(keyword: nil, status: nil, category: nil)
    scope = includes(:order)
    if keyword.present?
      pattern = "%#{keyword}%"
      scope = scope.left_joins(:order).where(
        "inquiries.subject ILIKE :pattern OR inquiries.customer_name ILIKE :pattern " \
        "OR inquiries.customer_contact ILIKE :pattern OR orders.order_number ILIKE :pattern",
        pattern: pattern
      )
    end
    scope = scope.where(status: status) if status.present? && STATUSES.key?(status)
    scope = scope.where(category: category) if category.present? && CATEGORIES.key?(category)
    scope
  end

  private

  def transition_to!(new_status, allowed, message, attributes = {})
    unless allowed
      errors.add(:base, message)
      raise ActiveRecord::RecordInvalid, self
    end
    update!(attributes.merge(status: new_status))
  end

  # 関連注文番号から注文を引く。空欄は紐付け解除として扱う
  def resolve_related_order
    return if @related_order_number.nil?

    number = @related_order_number.to_s.strip
    if number.empty?
      self.order = nil
      return
    end

    found = Order.find_by(order_number: number)
    if found
      self.order = found
    else
      errors.add(:related_order_number, "に該当する注文が見つかりません")
    end
  end
end
