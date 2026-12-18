# frozen_string_literal: true

# 注文のカード決済（Stripe Checkout、テスト環境前提）の状態判定と遷移。
# 決済の実行（セッション作成・Webhook受信）は Payments 配下のサービスが担い、
# ここには注文側の状態（未決済・決済済み・決済失敗）と、決済できる条件・
# 決済済み注文の保護だけを置く。
module OrderCardPayment
  extend ActiveSupport::Concern

  # 決済状態（SSoT）。クレジットカード以外の支払い方法では対象外として扱い、
  # 状態自体は未決済のまま保持する（表示は card_payment_status_label が正）
  PAYMENT_STATUSES = {
    "unpaid" => "未決済",
    "paid" => "決済済み",
    "failed" => "決済失敗"
  }.freeze

  # Stripe の最小決済金額（JPY）。これ未満の注文は決済セッションを作れない
  MINIMUM_CHARGE_AMOUNT = 50

  included do
    enum :payment_status, { unpaid: "unpaid", paid: "paid", failed: "failed" },
         prefix: :payment, validate: true

    # 金額に影響する変更（支払い方法・使用ポイント）があったら、作成済みの
    # 決済セッションは古い金額のままになるため破棄する（次回の決済開始で
    # 新しい金額のセッションを作り直す）。明細の変更は update_with_lines 側
    before_save :clear_stale_checkout_session, if: :checkout_session_stale?
    validate :payment_terms_unchanged_when_paid, on: :update
  end

  # 画面表示用の決済状態ラベル。カード以外の支払い方法は対象外
  def card_payment_status_label
    return "対象外" unless credit_card?

    PAYMENT_STATUSES[payment_status]
  end

  # カード決済を開始できる状態か（画面の操作出し分けとサービスのガードで共通）。
  # キーの有無は含めない（未設定時は画面で無効表示し、サービス側でも弾く）
  def card_payment_payable?
    credit_card? && !payment_paid? && !cancelled? && priced? &&
      total_amount >= MINIMUM_CHARGE_AMOUNT
  end

  # 決済できない理由（画面・サービスのエラー文言の正）。決済できる場合は nil
  def card_payment_unpayable_reason
    return "支払い方法がクレジットカードの注文だけ決済できます" unless credit_card?
    return "この注文は決済済みです" if payment_paid?
    return "キャンセルされた注文は決済できません" if cancelled?
    return "金額が未確定のため決済できません" unless priced?
    return "決済金額が#{MINIMUM_CHARGE_AMOUNT}円未満のため決済できません" if total_amount < MINIMUM_CHARGE_AMOUNT

    nil
  end

  # 決済セッションを作成済みとして記録する（Payments::CardPaymentCheckout から）。
  # 失敗状態から再試行した場合は未決済に戻す
  def record_checkout_session!(session_id)
    update!(stripe_checkout_session_id: session_id, payment_status: :unpaid)
  end

  # Webhook の決済完了を反映する。金額が注文金額と一致した場合だけ決済済みにし、
  # 一致しなければ失敗として記録する（金額の取り違えで決済済みにしない）。
  # 既に決済済みなら何もしない（Webhook の再送に耐える）。
  # 反映できたら true、金額不一致・対象外なら false を返す
  def mark_card_payment_paid!(amount:, payment_intent_id: nil)
    transaction do
      lock!
      return true if payment_paid?
      return false unless credit_card? && priced? && amount == total_amount

      update!(payment_status: :paid, paid_amount: amount, paid_at: Time.current,
              stripe_payment_intent_id: payment_intent_id.presence || stripe_payment_intent_id)
      true
    end
  end

  # Webhook の決済失敗・セッション失効を反映する。決済済みは上書きしない
  def mark_card_payment_failed!
    transaction do
      lock!
      return false if payment_paid?

      update!(payment_status: :failed, stripe_checkout_session_id: nil)
      true
    end
  end

  private

  def checkout_session_stale?
    persisted? && !payment_paid? && stripe_checkout_session_id.present? &&
      (will_save_change_to_payment_method? || will_save_change_to_used_points?)
  end

  def clear_stale_checkout_session
    self.stripe_checkout_session_id = nil
    self.payment_status = "unpaid"
  end

  # 決済済み注文の金額条件（支払い方法・使用ポイント）は変えられない。
  # 明細の変更は編集可否（editable?）と update_with_lines のガードで止める
  def payment_terms_unchanged_when_paid
    return unless payment_status_was == "paid"
    return unless will_save_change_to_payment_method? || will_save_change_to_used_points?

    errors.add(:base, "決済済みの注文は支払い方法・使用ポイントを変更できません")
  end
end
