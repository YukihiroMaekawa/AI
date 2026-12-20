# frozen_string_literal: true

class SalesUnit < ApplicationRecord
  APPLICATION_TERM_ATTRIBUTES = %i[
    code tour_id sale_method application_starts_at application_ends_at draw_at
    payment_deadline_at price target_audience seat_type_selection_enabled
  ].freeze

  include LabeledOptions
  include AuditLoggable

  belongs_to :tour
  has_many :product_plans, dependent: :restrict_with_error
  has_many :ticket_applications, dependent: :restrict_with_error

  before_validation :lock_for_application_term_change, if: :application_terms_changed?
  validates :code, presence: true, uniqueness: { scope: :tour_id }
  validates :name, presence: true
  validates :sale_method, inclusion: { in: %w[lottery first_come] }
  validates :price, numericality: { only_integer: true, greater_than: 0 },
                    allow_nil: true
  validate :application_schedule_valid
  validate :application_period_within_product_plans
  validate :code_and_tour_unchanged_while_product_plans_linked
  validate :lottery_terms_unchanged_with_applications

  scope :ordered, -> { joins(:tour).order("tours.code", "sales_units.code") }

  FILTER_KEYS = %i[code name].freeze

  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("sales_units.code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("sales_units.name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  def label
    "#{product_plan_code} #{name}"
  end

  def product_plan_code
    "#{tour.code}-#{code}"
  end

  def lottery?
    sale_method == "lottery"
  end

  def application_open?(at = Time.current)
    application_starts_at.present? && application_ends_at.present? &&
      application_starts_at <= at && application_ends_at >= at &&
      lottery_drawn_at.nil?
  end

  def self.sale_method_options
    [ { value: "lottery", label: "抽選" }, { value: "first_come", label: "先着" } ]
  end

  def self.seat_type_selection_options
    [ { value: true, label: "指定可能" }, { value: false, label: "指定なし" } ]
  end

  private

  def application_terms_changed?
    APPLICATION_TERM_ATTRIBUTES.any? { |attribute| will_save_change_to_attribute?(attribute) }
  end

  def lock_for_application_term_change
    self.class.lock.find(id) if persisted?
  end

  def application_schedule_valid
    schedule = [ application_starts_at, application_ends_at, draw_at, payment_deadline_at ]
    return if schedule.all?(&:nil?) && !lottery?
    return if schedule.all?(&:present?) && price.present? &&
              application_ends_at > application_starts_at &&
              draw_at >= application_ends_at &&
              payment_deadline_at > draw_at

    errors.add(:base, "価格・申込期間・抽選日時・入金期限を正しい順序で入力してください")
  end

  def application_period_within_product_plans
    return if application_starts_at.blank? || application_ends_at.blank?

    product_plans.reset.each do |plan|
      within_start = plan.sales_start_on.nil? || application_starts_at.to_date >= plan.sales_start_on
      within_end = plan.sales_end_on.nil? || application_ends_at.to_date <= plan.sales_end_on
      next if within_start && within_end

      errors.add(:base, "販売単位の申込期間は商品企画の販売期間内に設定してください")
      break
    end
  end

  def code_and_tour_unchanged_while_product_plans_linked
    return unless product_plans.exists? || ticket_applications.exists?
    return unless will_save_change_to_code? || will_save_change_to_tour_id?

    errors.add(:base, "商品企画が紐付いている販売単位のコードとツアーは変更できません")
  end

  def lottery_terms_unchanged_with_applications
    return unless ticket_applications.exists?
    return unless application_terms_changed?

    errors.add(:base, "申込がある販売単位の販売条件は変更できません")
  end
end
