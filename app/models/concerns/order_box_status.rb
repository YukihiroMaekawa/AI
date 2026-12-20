# frozen_string_literal: true

# 注文ステータスのうち、箱（伝票）の状態から導出される部分の責務。
# 箱割り済以降のステータス再計算（出庫・返品登録・返品取消の後に呼ぶ）と、
# 箱にまつわる判定・削除ガードを持つ。ステータス導出の正はここ1か所で、
# 出庫・返品の入口はすべて refresh_status_from_boxes! を通す。
module OrderBoxStatus
  extend ActiveSupport::Concern

  included do
    # 引当以降の注文は削除できない。引当済み数・箱（まとめ出荷の共通箱
    # 含む）・出荷履歴を1注文の削除で壊さないため
    before_destroy :ensure_deletable, prepend: true
  end

  # 箱（伝票）が存在する状態か（箱割り済以降）
  def boxed?
    Order::BOX_DERIVED_STATUSES.include?(status)
  end

  # 出庫済みまたは返品済みの箱が1つでもあるか（箱割り取消の可否判定に使う。
  # 返品済みの箱は出庫を経ているため、出庫済みと同様に取消を止める）
  def any_box_shipped_or_returned?
    # 関連がロード済みだとメモリ上の古い状態を見るため、DBへ直接問い合わせる
    containing_boxes.shipped_or_returned.exists?
  end

  # 箱割り取消ができるか（表示側の判定の正。箱割り済みで、出庫を経た
  # 箱が1つも無いこと）。一覧表示では関連が読み込み済みのため、その場合は
  # メモリ上で判定して注文ごとのクエリ（N+1）を出さない。
  # まとめ出荷の同梱注文側の箱まで含めた最終判定は、ロック後に
  # Shipping::BoxUnpacker が行う（表示と実行で判定の定義はここに寄せる）
  def unpackable?
    return false unless packed?

    return shipment_boxes.none?(&:shipped_or_returned?) if shipment_boxes.loaded?

    !any_box_shipped_or_returned?
  end

  # 自分の商品が入っている箱のスコープ（まとめ出荷の共通箱を含む）。
  # 集合の定義は shipment_boxes 関連が正（SSoT）で、ここはそのIDを
  # サブクエリにしたDB直接問い合わせ。関連がロード済みでもメモリ上の
  # 古い状態を見ず、常に最新状態で判定するために使う。
  # reorder(nil): 関連の並び順（sequence）は判定に不要で、DISTINCT と
  # 組み合わさるとサブクエリとして不正になるため外す。
  def containing_boxes
    ShipmentBox.where(id: shipment_boxes.reorder(nil).select(:id))
  end

  # 箱の状態から注文ステータスを再計算する（出庫・返品登録・返品取消の後に呼ぶ）。
  # - 未出庫（箱割り済）の箱だけなら箱割り済
  # - 未出庫の箱と出庫済み・返品済みの箱が混在すれば一部出荷済み
  #   （返品済みの箱は出庫を経ているため、出庫済みと同様に数える）
  # - 全箱が出庫完了（出庫済または返品済）したら、返品済の箱の割合で
  #   出荷済 / 一部返品 / 全返品 に分かれる
  # 箱割り前（未出荷・引当済）とキャンセルの注文には触らない。
  # 「全箱の状態」はDBへ問い合わせて判定する。メモリ上の関連は、
  # 関連ロード済みの order から別オブジェクトの箱を操作した場合に古くなるため。
  def refresh_status_from_boxes!
    # 注文行をロックしてから判定・遷移する。出庫・返品が同時に進んでも
    # 遷移は直列化され、売上計上・ポイント付与（record_sale_and_points）が
    # 二重に走らない。呼び出し側で既にロック済みでも同じトランザクション
    # 内の再ロックは問題ない
    transaction do
      lock!
      return unless Order::BOX_DERIVED_STATUSES.include?(status)

      # 関連がロード済みだと pluck がメモリ上の古い状態を返すため、DBへ直接問い合わせる。
      # まとめ出荷では「自分の商品が入った箱」の状態で判定する
      box_statuses = containing_boxes.pluck(:status).uniq
      return if box_statuses.empty?

      previous_status = status
      new_status = derived_status(box_statuses)
      update!(status: new_status) if status != new_status
      record_sale_and_points(previous_status, new_status)
    end
  end

  private

  # 箱ステータスの集合から注文ステータスを導出する
  def derived_status(box_statuses)
    return "partially_shipped" if box_statuses.include?("packed") && box_statuses.size > 1
    if has_ticket_lines? && !tickets_issued? &&
       box_statuses.any? { |box_status| %w[shipped returned].include?(box_status) }
      return "partially_shipped"
    end
    return "packed" if box_statuses.include?("packed")
    return "fully_returned" if box_statuses.all? { |box_status| box_status == "returned" }
    return "partially_returned" if box_statuses.include?("returned")

    "shipped"
  end

  # 全箱の出荷が完了した遷移（箱割り済・一部出荷済み→出荷済/一部返品/全返品）で
  # 売上を計上し、ポイントを付与する。一部出荷済みの間はどちらも行わない。
  # 出荷完了前に返品済みの箱がある場合は、付与直後に返品割合分の
  # 付与取消も行う（売上は返品登録時にマイナス計上する。
  # Sales::SalesRecorder::RecordSale 参照）
  def record_sale_and_points(previous_status, new_status)
    return unless %w[packed partially_shipped].include?(previous_status) &&
                  %w[shipped partially_returned fully_returned].include?(new_status)

    Orders::RecordSaleAndPoints.call(self)
  end

  def ensure_deletable
    # 注文行をロックしてから状態を確認し直す。引当との同時実行でも
    # 引当済みになった注文を削除して引当済み数を残すことがない
    lock!
    if containing_boxes.exists? || ShipmentBox.where(order_id: id).exists?
      errors.add(:base, "箱割り済みの注文は削除できません。先に箱割りを取り消してください")
      throw(:abort)
    end
    return if deletable? && !allocations.exists?

    errors.add(:base, "引当済みの注文は削除できません。先に引当を取り消してください")
    throw(:abort)
  end
end
