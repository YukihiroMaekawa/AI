# frozen_string_literal: true

# 売上データの計上を一手に担うサービス（お金の処理のため冪等性を二重に担保する）。
#
# - 売上（kind=sale）: 注文の全箱出荷完了（箱割り済→出荷済/一部返品/全返品の遷移）で
#   注文明細単位に計上する。ポイント付与（CustomerPoints.earn!）と同じタイミング。
# - 返品（kind=return）: 返品登録時に箱明細を注文明細ごとに集計してマイナス計上する。
#   返品取消ではマイナス行を削除する（ShipmentReturn の dependent destroy）。
#   ポイントは返品しても取り消さない方針だが、売上は返品分を差し引いた
#   純額が実態のため、売上だけマイナス計上する。
# - 出荷完了前に返品登録されていた箱（一部箱だけ出庫→返品→残り箱が出庫）は、
#   売上計上のタイミングで返品分も同時にマイナス計上する。
#   マイナスだけが売上より前に立つ期間集計の歪みを避けるため。
# - 価格未設定の明細は金額が確定しないため計上しない（価格設定済みの明細だけ計上する。
#   ポイントが注文単位で止まるのと違い、売上は明細単位のため部分計上できる）。
#   出荷後に商品価格を設定しても遡って計上はしない（注文時点スナップショット主義）。
#
# 税額の明細按分:
# 税額の計算ルールは TaxCalculator（税率ごとに合計して1円未満切り捨て）が正で、
# 明細単位の税額はその税率グループ税額を按分する。各明細は税抜金額×税率の
# 切り捨てとし、端数はグループ内で最大金額の明細（同額は先頭）に寄せる。
# これにより明細税額の合計は注文の税額と一致する。
# 返品の税額は売上行の税額を数量比で按分し、最終返品で残額を取るため、
# 全量返品で税額まで完全に相殺される。
#
# 二重計上防止は、計上済みチェックとDBの部分一意インデックス
# （売上は明細ごと、返品は返品記録×明細ごと）の二重防御。
class SalesRecorder
  class << self
    # 出荷完了時の売上計上（注文明細単位）。既に返品登録済みの箱があれば
    # その分のマイナス計上も同じ売上日で行う。
    # 新たに計上した明細がある場合だけ sale.recorded を発火する
    # （再実行で計上済み明細しか無い場合は発火しない）。
    # 呼び出し元（注文ステータス遷移）のトランザクション内で発火するため、
    # 配送レコードの作成も同じトランザクションに含まれる
    def record_sale!(order, sale_date: Time.zone.today)
      lines = order.order_lines.includes(:product).select(&:priced?)
      tax_by_line_id = allocate_tax(lines)
      recorded = lines.filter_map do |line|
        next if SalesRecord.exists?(kind: "sale", order_line_id: line.id)

        SalesRecord.create!(
          sale_date: sale_date, kind: "sale",
          customer: order.customer, order: order, order_number: order.order_number,
          order_line: line, product: line.product,
          product_code: line.product.code, product_name: line.product.name,
          quantity: line.quantity, unit_price: line.unit_price,
          tax_rate: line.tax_rate,
          amount_excluding_tax: line.amount,
          tax_amount: tax_by_line_id.fetch(line.id),
          amount_including_tax: line.amount + tax_by_line_id.fetch(line.id)
        )
      end
      record_pending_returns!(order, sale_date: sale_date)
      dispatch_sale_recorded(order, recorded)
      recorded
    end

    # 返品登録時のマイナス計上（箱明細を注文明細ごとに集計）。
    # 売上未計上の明細（出荷完了前の返品）はここでは計上せず、
    # 売上計上時に record_sale! が拾う
    def record_return!(shipment_return, sale_date: Time.zone.today)
      returned_quantities(shipment_return.shipment_box).each do |line, quantity|
        sale = SalesRecord.find_by(kind: "sale", order_line_id: line.id)
        next if sale.nil?
        next if SalesRecord.exists?(kind: "return",
                                    shipment_return_id: shipment_return.id,
                                    order_line_id: line.id)

        amount_excluding_tax = quantity * sale.unit_price
        tax_amount = return_tax_amount(sale, quantity)
        SalesRecord.create!(
          sale_date: sale_date, kind: "return",
          customer_id: sale.customer_id, order_id: sale.order_id,
          order_number: sale.order_number,
          order_line: line, product_id: sale.product_id,
          product_code: sale.product_code, product_name: sale.product_name,
          shipment_return: shipment_return,
          quantity: -quantity, unit_price: sale.unit_price,
          tax_rate: sale.tax_rate,
          amount_excluding_tax: -amount_excluding_tax,
          tax_amount: -tax_amount,
          amount_including_tax: -(amount_excluding_tax + tax_amount)
        )
      end
    end

    private

    # 売上計上の Webhook 通知（計上した明細が1件以上あるときだけ）
    def dispatch_sale_recorded(order, recorded)
      return if recorded.empty?

      WebhookDispatcher.dispatch(
        event: "sale.recorded",
        data: Api::V1::SaleSerializer.new(order, recorded).as_json,
        subject_label: WebhookPayload.subject_label(order)
      )
    end

    # 出荷完了前に返品登録されていた箱のマイナス計上。
    # まとめ出荷の共通箱では他注文の明細も含まれるが、他注文が未計上なら
    # その明細はスキップされ、他注文の計上時に拾われる
    def record_pending_returns!(order, sale_date:)
      order.containing_boxes.where(status: "returned").includes(:shipment_return).each do |box|
        next if box.shipment_return.nil?

        record_return!(box.shipment_return, sale_date: sale_date)
      end
    end

    # 箱の中身を注文明細ごとの数量に集計する（1明細が複数の引当・箱明細に
    # 分かれていても合算する）
    def returned_quantities(box)
      box.items.includes(allocation: :order_line)
         .group_by { |item| item.allocation.order_line }
         .transform_values { |items| items.sum(&:quantity) }
    end

    # 税率グループ税額（TaxCalculator）の明細按分。
    # 戻り値は order_line.id => 税額
    def allocate_tax(lines)
      lines.group_by(&:tax_rate).each_with_object({}) do |(rate, grouped), result|
        grouped.each { |line| result[line.id] = line.amount * rate / 100 }
        group_tax = TaxCalculator.breakdown(grouped).first[:tax_amount]
        remainder = group_tax - grouped.sum { |line| result[line.id] }
        # 端数は最大金額の明細（同額は先頭＝IDの小さい方）に寄せる
        target = grouped.max_by { |line| [ line.amount, -line.id ] }
        result[target.id] += remainder
      end
    end

    # 返品分の税額（正数）。売上行の税額を数量比で按分し、
    # 累計返品数量が売上数量に達する最終返品では残額を全額取る
    def return_tax_amount(sale, return_quantity)
      already = SalesRecord.where(kind: "return", order_line_id: sale.order_line_id)
      already_quantity = -already.sum(:quantity)
      already_tax = -already.sum(:tax_amount)
      if already_quantity + return_quantity >= sale.quantity
        sale.tax_amount - already_tax
      else
        sale.tax_amount * return_quantity / sale.quantity
      end
    end
  end
end
