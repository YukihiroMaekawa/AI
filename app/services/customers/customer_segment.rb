# frozen_string_literal: true

# メール通知の宛先セグメント抽出。条件はすべて任意で、指定されたものだけを
# AND で重ねる。判定はサーバー側が正で、画面は条件入力と結果表示に徹する。
#
# 条件:
# - min_point_balance: ポイント残高がこの値以上
# - has_expiring_points: 30日以内（PointLot::EXPIRING_SOON_DAYS）に
#   失効するポイント（残りのあるロット）を持つ
# - min_orders_count: 注文件数がこの値以上
# - min_rank: 顧客ランクがこの値以上（判定は Customers::CustomerRank が正）
# - last_order_before_days: 最終注文がこの日数以上前（休眠顧客の抽出）。
#   include_never_ordered が真なら、注文が1件もない顧客も含める
class Customers::CustomerSegment
  CONDITIONS = %i[min_point_balance has_expiring_points min_orders_count min_rank
                  last_order_before_days include_never_ordered].freeze

  def initialize(params = {})
    @params = params.to_h.with_indifferent_access
  end

  # 画面へ戻す条件（入力値をそのまま文字列で保持する）
  def conditions
    CONDITIONS.to_h { |key| [ key, @params[key].to_s ] }
  end

  # 保存用の条件（有効なものだけ。数値は整数、真偽値は boolean に寄せる）
  def stored_conditions
    {
      min_point_balance: min_point_balance,
      has_expiring_points: has_expiring_points? || nil,
      min_orders_count: min_orders_count,
      min_rank: min_rank,
      last_order_before_days: last_order_before_days,
      include_never_ordered: include_never_ordered? || nil
    }.compact
  end

  # 候補顧客（注文件数・最終注文日つき、顧客コード順）。
  # メール未登録の顧客も候補には出す（画面で対象外と分かるようにし、
  # 送信可否の判定 mailable はサーバー側で付ける）。
  def candidates
    scope = apply_conditions(base_scope)
    return scope unless min_rank

    filter_by_rank(scope)
  end

  # 表示上限つきの候補と総件数（画面表示用）。候補が大量にあっても
  # props と画面が際限なく大きくならないよう、先頭 limit 件だけを返し、
  # 総件数を併せて知らせる。ランク条件がある場合は導出値での絞り込みが
  # 必要なため全件を確定してから切り取る
  def candidates_with_total(limit:)
    scope = apply_conditions(base_scope)
    return rank_candidates_with_total(scope, limit) if min_rank

    { candidates: scope.limit(limit).to_a, total: count_candidates(scope) }
  end

  private

  def rank_candidates_with_total(scope, limit)
    all = filter_by_rank(scope)
    { candidates: all.first(limit), total: all.size }
  end

  # 候補の総件数。group / having 付きの count はグループごとの
  # ハッシュになるため、サブクエリにして数える
  def count_candidates(scope)
    Customer.from(scope.reselect("customers.id"), :customers).count
  end

  # 候補の土台（注文件数・最終注文日つき、顧客コード順）
  def base_scope
    Customer.left_joins(:orders)
            .select("customers.*, COUNT(orders.id) AS orders_count, " \
                    "MAX(orders.created_at) AS last_ordered_at")
            .group("customers.id")
            .order("customers.code")
  end

  # 指定された条件だけを AND で重ねる
  def apply_conditions(scope)
    scope = scope.where(point_balance: min_point_balance..) if min_point_balance
    if has_expiring_points?
      scope = scope.where(id: PointLot.expiring_soon.select(:customer_id))
    end
    if min_orders_count
      scope = scope.having("COUNT(orders.id) >= ?", min_orders_count)
    end
    scope = apply_last_order_condition(scope) if last_order_before_days
    scope
  end

  def apply_last_order_condition(scope)
    threshold = last_order_before_days.days.ago
    if include_never_ordered?
      scope.having("MAX(orders.created_at) IS NULL OR MAX(orders.created_at) <= ?", threshold)
    else
      scope.having("MAX(orders.created_at) <= ?", threshold)
    end
  end

  # ランクは累計購入金額からの導出値のため、候補を確定してから
  # まとめて集計した累計で絞り込む
  def filter_by_rank(scope)
    customers = scope.to_a
    amounts = Customers::CustomerRank.cumulative_amounts(customers.map(&:id))
    customers.select do |customer|
      Customers::CustomerRank.tier_for(amounts.fetch(customer.id, 0))[:rank] >= min_rank
    end
  end

  def min_point_balance
    parse_non_negative_integer(@params[:min_point_balance])
  end

  def has_expiring_points?
    ActiveModel::Type::Boolean.new.cast(@params[:has_expiring_points]) || false
  end

  def min_orders_count
    parse_non_negative_integer(@params[:min_orders_count])
  end

  # ランク範囲外の値は「条件なし」として扱う
  def min_rank
    rank = parse_non_negative_integer(@params[:min_rank])
    rank if rank && Customers::CustomerRank.ranks.include?(rank)
  end

  def last_order_before_days
    parse_non_negative_integer(@params[:last_order_before_days])
  end

  def include_never_ordered?
    ActiveModel::Type::Boolean.new.cast(@params[:include_never_ordered]) || false
  end

  # 空欄・不正値は「条件なし」として扱う（画面の数値入力が正）
  def parse_non_negative_integer(value)
    return nil if value.blank?

    number = Integer(value.to_s, exception: false)
    number if number && number >= 0
  end
end
