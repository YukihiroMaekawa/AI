# frozen_string_literal: true

# クーポン管理（発行・対象顧客選択・クーポン商品への紐付け）。
# 紐付けの検証（期間重複・クーポンフラグ）はモデル側が持ち、
# ここはパラメータ解釈と保存の流れだけを行う。
class CouponsController < ApplicationController
  wrap_parameters :coupon, include: [ :code, :name, :discount_type, :discount_value,
                                      :starts_on, :ends_on, :all_customers,
                                      :customer_ids, :product_ids ]

  def index
    scope = Coupon.includes(:customers, :products, :coupon_customers, :product_coupons)
                  .search(**filter_params_for(Coupon))
    coupons, pagination = paginate(scope)
    render inertia: "coupons/index", props: {
      coupons: coupons.map { |coupon| CouponSerializer.new(coupon).base },
      pagination: pagination,
      filters: filter_params_for(Coupon)
    }
  end

  def new
    render inertia: "coupons/new", props: form_props(
      code: "", name: "", discount_type: "fixed", discount_value: "",
      starts_on: Time.zone.today.iso8601, ends_on: "", all_customers: false,
      customer_ids: [], product_ids: []
    )
  end

  def create
    coupon = Coupon.new(coupon_attributes)
    if save_with_links(coupon)
      redirect_to coupons_path
    else
      redirect_with_errors(new_coupon_path, coupon)
    end
  end

  def edit
    coupon = Coupon.includes(:coupon_customers, :product_coupons).find(params[:id])
    render inertia: "coupons/edit", props: form_props(CouponSerializer.new(coupon).form)
  end

  def update
    coupon = Coupon.find(params[:id])
    coupon.assign_attributes(coupon_attributes.except(:code))
    if save_with_links(coupon)
      redirect_to coupons_path
    else
      redirect_with_errors(edit_coupon_path(coupon), coupon)
    end
  end

  def destroy
    destroy_and_redirect(Coupon.find(params[:id]), coupons_path)
  end

  private

  def form_props(coupon)
    {
      coupon: coupon,
      discount_types: Coupon.discount_type_options,
      customers: Customer.labeled_options,
      coupon_products: Product.where(coupon: true).labeled_options
    }
  end

  def coupon_attributes
    params.require(:coupon).permit(:code, :name, :discount_type, :discount_value,
                                   :starts_on, :ends_on, :all_customers)
  end

  def customer_ids
    Array(params.require(:coupon).permit(customer_ids: [])[:customer_ids])
      .reject(&:blank?).map(&:to_i).uniq
  end

  def product_ids
    Array(params.require(:coupon).permit(product_ids: [])[:product_ids])
      .reject(&:blank?).map(&:to_i).uniq
  end

  # 本体と対象顧客・商品紐付けを1トランザクションで保存する。
  # クーポン行を先にロック（更新）してから紐付けを変えることで、
  # 注文登録側のロック確認と競合しない。検証エラーは coupon に集める。
  def save_with_links(coupon)
    if !coupon.all_customers? && customer_ids.empty?
      coupon.errors.add(:base, "対象顧客を選択するか、全顧客対象にしてください")
      return false
    end

    Coupon.transaction do
      coupon.save!
      coupon.lock!
      replace_customers(coupon)
      replace_products(coupon)
    end
    true
  rescue ActiveRecord::RecordInvalid => e
    copy_errors(coupon, e.record)
    false
  end

  def replace_customers(coupon)
    ids = coupon.all_customers? ? [] : customer_ids
    coupon.coupon_customers.where.not(customer_id: ids).destroy_all
    (ids - coupon.coupon_customers.pluck(:customer_id)).each do |customer_id|
      coupon.coupon_customers.create!(customer_id: customer_id)
    end
  end

  def replace_products(coupon)
    ids = product_ids
    coupon.product_coupons.where.not(product_id: ids).destroy_all
    (ids - coupon.product_coupons.pluck(:product_id)).each do |product_id|
      coupon.product_coupons.create!(product_id: product_id)
    end
  end

  def copy_errors(coupon, record)
    return if record.equal?(coupon)

    record.errors.each do |error|
      coupon.errors.add(:base, error.full_message)
    end
  end
end
