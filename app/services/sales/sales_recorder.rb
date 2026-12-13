# frozen_string_literal: true

# 売上データの計上の入口（お金の処理のため冪等性を二重に担保する）。
# 操作ごとの実装は配下の実行クラス（.call）に分ける:
# - 売上計上: RecordSale、返品マイナス計上: RecordReturn
#
# - 売上（kind=sale）: 注文の全箱出荷完了（箱割り済→出荷済/一部返品/全返品の遷移）で
#   注文明細単位に計上する。ポイント付与（Customers::CustomerPoints.earn!）と同じタイミング。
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
class Sales::SalesRecorder
  class << self
    # 出荷完了時の売上計上。実装は RecordSale
    def record_sale!(order, sale_date: Time.zone.today)
      RecordSale.call(order, sale_date: sale_date)
    end

    # 返品登録時のマイナス計上。実装は RecordReturn
    def record_return!(shipment_return, sale_date: Time.zone.today)
      RecordReturn.call(shipment_return, sale_date: sale_date)
    end
  end
end
