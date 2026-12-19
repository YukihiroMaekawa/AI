# frozen_string_literal: true

# クーポン管理（発行・対象顧客選択・販売用商品CDへの紐付け）。
# 紐付けの検証（期間重複・クーポンフラグ）と保存の流れはモデル側が持ち、
# ここはパラメータ解釈だけを行う。
class CouponsController < ApplicationController
  # フォーム項目の正。wrap_parameters の include と permit で共用する
  # （customer_ids / product_variant_ids は配列のため permit 側の形式が異なり、wrap にだけ列挙する）
  FORM_FIELDS = %i[code name discount_type discount_value starts_on ends_on all_customers].freeze

  wrap_parameters :coupon, include: [ *FORM_FIELDS, :customer_ids, :product_variant_ids ]

  def index
    scope = Coupon.includes(:customers, :product_variants, :coupon_customers, :product_variant_coupons)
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
      customer_ids: [], product_variant_ids: []
    )
  end

  def create
    coupon = Coupon.new(coupon_attributes)
    unless coupon.save_with_links(customer_ids: customer_ids, product_variant_ids: product_variant_ids)
      return redirect_with_errors(new_coupon_path, coupon)
    end

    redirect_to coupons_path
  end

  def edit
    coupon = Coupon.includes(:coupon_customers, :product_variant_coupons).find(params[:id])
    render inertia: "coupons/edit", props: form_props(CouponSerializer.new(coupon).form)
  end

  def update
    coupon = Coupon.find(params[:id])
    coupon.assign_attributes(coupon_attributes.except(:code))
    unless coupon.save_with_links(customer_ids: customer_ids, product_variant_ids: product_variant_ids)
      return redirect_with_errors(edit_coupon_path(coupon), coupon)
    end

    redirect_to coupons_path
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
      coupon_variants: ProductVariant.coupon_options
    }
  end

  def coupon_attributes
    params.require(:coupon).permit(*FORM_FIELDS)
  end

  def customer_ids
    Array(params.require(:coupon).permit(customer_ids: [])[:customer_ids])
      .reject(&:blank?).map(&:to_i).uniq
  end

  def product_variant_ids
    Array(params.require(:coupon).permit(product_variant_ids: [])[:product_variant_ids])
      .reject(&:blank?).map(&:to_i).uniq
  end
end
