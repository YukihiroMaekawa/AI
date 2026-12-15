# frozen_string_literal: true

# 返品の記録。対象は出荷済みの箱（伝票）単位で、数量は箱の全量のみ。
# 登録時点では在庫を変更せず、別操作の在庫戻し（Shipping::ReturnRestocker）で
# 元の棚・ロットへ全量を戻す。ステータスは連動する:
# 登録で箱が出庫済→返品済になり、取消で返品済→出庫済へ戻る。
# 注文ステータスは箱の状態から再計算する（一部返品／全返品／出荷済）。
# 同じ箱への登録は1回まで（DBの一意制約とバリデーションの両方で担保する）。
# 在庫戻し後は返品取消も戻しの取消もできない。
# 付与済みポイントは返品割合に応じて取り消し、返品取消で復元する
# （Customers::CustomerPoints::ReconcileReturnRevocation）。
class ShipmentReturn < ApplicationRecord
  include AuditLoggable
  belongs_to :shipment_box
  belongs_to :return_reason
  # 返品のマイナス売上（登録時に計上し、取消で一緒に削除する）
  has_many :sales_records, dependent: :destroy

  validates :shipment_box, uniqueness: true
  # 登録可否（箱が出庫済みか・未登録か）の判定は、注文・箱の行を
  # ロックしてから行う。ロック前の判定だけだと、同じ箱への同時登録や
  # 出庫・箱割り取消との重なりで両方ともチェックを通ってしまう。
  # ロック順は注文（ID順）→箱で、出庫・箱割り取消と統一する
  before_validation :lock_box_and_orders, on: :create
  # 登録時点の箱ステータスだけを見る（登録後は箱が返品済になるため、
  # 在庫戻し日時の更新などでは検証しない）
  validate :box_must_be_shipped, on: :create

  # 在庫戻し後は返品取消できない（戻しの取消も無いため、履歴を消させない）
  before_destroy :ensure_not_restocked, prepend: true
  # 返品取消の Webhook ペイロードは削除直前に捕捉する（削除後は関連が読めないため）
  before_destroy :capture_webhook_cancelled_payload

  # 箱・注文のステータス連動は、登録・取消と同じトランザクションで行う
  after_create :mark_box_returned
  # 返品分の売上マイナス計上（売上未計上の注文では計上時に拾う）
  after_create :record_return_sales
  # 付与ポイントの取消（登録時）と復元（取消時）。箱ステータスを
  # 先に連動させてから、現在の返品状態で取消目標を求め直す
  after_create :reconcile_point_revocation
  after_destroy :mark_box_shipped
  after_destroy :reconcile_point_revocation
  # Webhook 通知はコミット後に発火する（WebhookNotifiable と同じ流儀。
  # 在庫戻しの return.restocked は Shipping::ReturnRestocker が発火する）
  after_commit :dispatch_webhook_created, on: :create
  after_commit :dispatch_webhook_cancelled, on: :destroy

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # 在庫戻し済みか
  def restocked?
    restocked_at.present?
  end

  # 在庫戻しを実行できるか（判定はサーバー側が持ち、画面は表示に徹する）
  def restockable?
    !restocked?
  end

  # 返品取消できるか（在庫戻し後は不可）
  def cancellable?
    !restocked?
  end

  private

  def lock_box_and_orders
    return if shipment_box.nil? || !shipment_box.persisted?

    shipment_box.member_orders.each(&:lock!)
    shipment_box.lock!
  end

  def ensure_not_restocked
    # 在庫戻し（ReturnRestocker）との同時実行で、戻し済み判定を
    # すり抜けないよう、返品行をロックして最新値で判定する
    lock! if persisted?
    return unless restocked?

    errors.add(:base, "在庫戻し済みの返品は取り消せません")
    throw :abort
  end

  # 返品は出庫済みの箱だけが対象（出庫前の箱は返品ではないため。
  # 返品済みの箱への再登録は一意性バリデーションでも弾かれる）
  def box_must_be_shipped
    return if shipment_box.nil? || shipment_box.shipped?

    errors.add(:shipment_box, "は出荷済みの箱のみ返品登録できます")
  end

  def mark_box_returned
    shipment_box.update!(status: "returned")
    # まとめ出荷の箱では同梱した全注文に一部返品／全返品を反映する
    shipment_box.member_orders.each(&:refresh_status_from_boxes!)
  end

  def record_return_sales
    Sales::SalesRecorder::RecordReturn.call(self)
  end

  # 同梱した全注文について付与取消・復元を現在の返品状態へ寄せる。
  # 箱ごと削除される経路では箱が既に無ければ何もしない
  def reconcile_point_revocation
    box = ShipmentBox.find_by(id: shipment_box_id)
    return if box.nil?

    box.member_orders.each do |order|
      Customers::CustomerPoints::ReconcileReturnRevocation.call(order)
    end
  end

  # 取消時は箱を出庫済へ戻し、注文ステータスも再計算する。
  # 箱ごと削除される経路（注文・箱の削除に伴う dependent destroy）では、
  # 箱が既に無ければ何もしない
  def mark_box_shipped
    box = ShipmentBox.find_by(id: shipment_box_id)
    return if box.nil? || !box.returned?

    box.update!(status: "shipped")
    box.member_orders.each(&:refresh_status_from_boxes!)
  end

  def dispatch_webhook_created
    Webhooks::Dispatcher.dispatch_event("return.created", self)
  end

  def capture_webhook_cancelled_payload
    @webhook_cancelled_data = Webhooks::Payload.data_for("return.cancelled", self)
    @webhook_cancelled_label = Webhooks::Payload.subject_label(self)
  end

  def dispatch_webhook_cancelled
    Webhooks::Dispatcher.call(
      event: "return.cancelled",
      data: @webhook_cancelled_data,
      subject_label: @webhook_cancelled_label
    )
  end
end
