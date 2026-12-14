# frozen_string_literal: true

# 仕入先マスター。入庫予定と発注が仕入先コード（CD）で参照し、
# 商品マスターの既定仕入先からも参照される。
class Supplier < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  # 住所と支払いアドレスは監査ログへ複製しない
  audit_excluded_attributes %i[address usdt_payment_address solana_payment_address
                                ethereum_payment_address]

  has_many :inbound_schedules, dependent: :restrict_with_error
  has_many :purchase_orders, dependent: :restrict_with_error
  has_many :default_products, class_name: "Product", foreign_key: :default_supplier_id,
           dependent: :restrict_with_error, inverse_of: :default_supplier

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  before_validation do
    self.usdt_payment_address = usdt_payment_address&.strip.presence
    self.solana_payment_address = solana_payment_address&.strip.presence
    self.ethereum_payment_address = ethereum_payment_address&.strip.presence
  end
  validate :usdt_payment_address_format
  validate :solana_payment_address_format
  validate :ethereum_payment_address_format

  # USDT支払いテストを実行できるか（画面のボタン表示判定はサーバー側で持つ）
  def payment_testable?
    usdt_payment_address.present?
  end

  # USDC支払いテストを実行できるか（画面のボタン表示判定はサーバー側で持つ）
  def usdc_payment_testable?
    solana_payment_address.present?
  end

  # Ethereum支払いテストを実行できるか
  def ethereum_payment_testable?
    ethereum_payment_address.present?
  end

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def label
    "#{code} #{name}"
  end

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name].freeze

  # 仕入先マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  private

  # USDT受け取りアドレスは任意。入れる場合はTRONアドレス形式のみ
  def usdt_payment_address_format
    return if usdt_payment_address.blank?
    return if Payments::TronAddress.valid?(usdt_payment_address.strip)

    errors.add(:usdt_payment_address, "はTRONアドレスの形式で入力してください")
  end

  # Solana受け取りアドレスは任意。入れる場合はSolanaアドレス形式のみ
  def solana_payment_address_format
    return if solana_payment_address.blank?
    return if Payments::SolanaAddress.valid?(solana_payment_address.strip)

    errors.add(:solana_payment_address, "はSolanaアドレスの形式で入力してください")
  end

  # Ethereum受け取りアドレスは任意。入れる場合はEthereumアドレス形式のみ
  def ethereum_payment_address_format
    return if ethereum_payment_address.blank?
    return if Payments::EthereumAddress.valid?(ethereum_payment_address.strip)

    errors.add(:ethereum_payment_address, "はEthereumアドレスの形式で入力してください")
  end

  def ensure_not_referenced
    errors.add(:base, "入庫予定が存在する仕入先は削除できません") if inbound_schedules.exists?
    errors.add(:base, "発注が存在する仕入先は削除できません") if purchase_orders.exists?
    if default_products.exists?
      errors.add(:base, "既定仕入先として設定されている仕入先は削除できません")
    end
    throw(:abort) if errors[:base].any?
  end
end
