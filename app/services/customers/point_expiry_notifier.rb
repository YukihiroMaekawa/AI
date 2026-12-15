# frozen_string_literal: true

# ポイント失効前の顧客通知。有効期限の30日前と7日前に、残りのある
# ロットを持つ顧客へメールで知らせる（毎日1回のジョブから呼ぶ）。
#
# 重複送信の防止は PointExpiryNotice の一意制約（ロット×通知タイミング）
# が担う。送信済みのロットへは再送せず、送信に失敗した通知だけを
# 翌日以降に再試行する（期限を過ぎたロット・残りが0になったロットは除く）。
# メールアドレス未登録の顧客は対象外で、通知履歴も作らない
# （次のタイミングまでに登録されればそちらで送れる）。
class Customers::PointExpiryNotifier
  # 通知タイミング（有効期限の何日前か）。30日は「期限が近い」の
  # 判定日数（PointLot::EXPIRING_SOON_DAYS）と揃える
  NOTICE_DAYS = [ PointLot::EXPIRING_SOON_DAYS, 7 ].freeze

  def self.call(today: Date.current, mailer: CustomerMailer)
    new(today: today, mailer: mailer).call
  end

  def initialize(today:, mailer:)
    @today = today
    @mailer = mailer
    @counts = Hash.new(0)
    @attempted_notice_ids = []
  end

  def call
    NOTICE_DAYS.each { |days| notify_due_lots(days) }
    retry_failed_notices
    @counts.slice(:sent, :failed, :skipped)
           .reverse_merge(sent: 0, failed: 0, skipped: 0)
  end

  private

  # 今日が通知日（期限の days 日前）に当たるロットへ送る
  def notify_due_lots(days)
    due_lots(days).find_each do |lot|
      next @counts[:skipped] += 1 if lot.customer.email.blank?

      notice = build_notice(lot, days)
      next @counts[:skipped] += 1 unless notice

      deliver(notice)
    end
  end

  def due_lots(days)
    notified_lot_ids = PointExpiryNotice.where(notice_days: days).select(:point_lot_id)
    PointLot.available
            .where(expires_on: @today + days)
            .where.not(id: notified_lot_ids)
            .includes(:customer)
  end

  # 通知履歴を作る。並行実行で先に作られていたら nil（重複送信しない）
  def build_notice(lot, days)
    PointExpiryNotice.create!(point_lot: lot, notice_days: days,
                              email: lot.customer.email)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    nil
  end

  # 送信失敗した通知の再試行。期限を過ぎたロットと残り0のロット、
  # 今回の実行で試行済みの通知は除く（再試行は翌日以降）
  def retry_failed_notices
    PointExpiryNotice.failed
                     .where.not(id: @attempted_notice_ids)
                     .joins(:point_lot)
                     .where(point_lots: { expires_on: @today.. })
                     .where("point_lots.remaining_points > 0")
                     .includes(point_lot: :customer)
                     .find_each do |notice|
      customer = notice.point_lot.customer
      next @counts[:skipped] += 1 if customer.email.blank?

      notice.update!(email: customer.email)
      deliver(notice)
    end
  end

  # 送信と結果記録。通知行をロックして状態を再確認するため、
  # 並行実行でも送信済みへ再送しない。1件の失敗では止めない
  def deliver(notice)
    @attempted_notice_ids << notice.id
    notice.with_lock do
      next @counts[:skipped] += 1 if notice.sent?

      @mailer.point_expiry_notice(notice).deliver_now
      notice.mark_sent!
      @counts[:sent] += 1
    end
  rescue StandardError => e
    notice.mark_failed!(e)
    @counts[:failed] += 1
  end
end
