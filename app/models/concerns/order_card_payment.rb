# frozen_string_literal: true

# 注文のカード決済（Stripe、テスト環境前提）の状態判定と遷移。
# 一般的な流れに合わせ、注文時はカード登録＋1円与信→取り消し、
# 注文の全履行が完了したらバッチで注文金額を決済する。
# 決済の実行（Checkout setup・与信・バッチ決済・Webhook受信）は
# Payments 配下のサービスが担い、ここには注文側の状態
# （カード未登録・与信済み・決済済み・決済失敗）と、登録・決済できる
# 条件、決済済み注文の保護だけを置く。
# クレカのやり取りは CardPaymentHistory、入金済みの記録は
# OrderPayment が持つ。
module OrderCardPayment
  extend ActiveSupport::Concern

  # 決済状態（SSoT）。クレジットカード以外の支払い方法では対象外として扱い、
  # 状態自体は未決済のまま保持する（表示は card_payment_status_label が正）
  PAYMENT_STATUSES = {
    "unpaid" => "未決済",
    "paid" => "決済済み",
    "failed" => "決済失敗"
  }.freeze

  # 注文時の与信額（円）。カードが生きているかだけ確認し、すぐ取り消す
  AUTHORIZATION_AMOUNT = 1

  # Stripe の最小決済金額（JPY）。これ未満の注文は決済できない
  MINIMUM_CHARGE_AMOUNT = 50

  # すべての履行が完了したステータス（出荷後の返品済みと発券完了も含める）
  FULFILLED_STATUSES = %w[shipped ticket_issued partially_returned fully_returned].freeze

  included do
    enum :payment_status, { unpaid: "unpaid", paid: "paid", failed: "failed" },
         prefix: :payment, validate: true

    has_one :order_payment, dependent: :destroy, inverse_of: :order
    has_many :card_payment_histories, dependent: :destroy, inverse_of: :order

    # 支払い方法が変わったら、前の方法で登録したカードは使えないため外す
    # （決済済みは payment_terms_unchanged_when_paid で変更自体を止める）。
    # 明細・使用ポイントの変更ではカードはそのまま使える
    # （決済金額は出庫後のバッチで確定金額を使うため）
    before_save :clear_card_on_payment_method_change,
                if: :payment_method_change_clears_card?
    validate :payment_terms_unchanged_when_paid, on: :update

    # バッチ決済の対象（全て出庫済み・カード登録済み・未決済）。
    # 決済失敗は再試行しないため対象に含めない
    scope :card_charge_targets, lambda {
      where(payment_method: "credit_card", payment_status: "unpaid",
            status: FULFILLED_STATUSES)
        .where.not(stripe_customer_id: [ nil, "" ])
        .where.not(stripe_payment_method_id: [ nil, "" ])
        .order(:delivery_date, :order_number)
    }
  end

  # カードが登録済みか（出庫後のバッチ決済に使える状態か）
  def card_registered?
    stripe_customer_id.present? && stripe_payment_method_id.present?
  end

  # 画面表示用の決済状態ラベル。カード以外は対象外、決済前は
  # カード登録・与信の進み具合で出し分ける
  def card_payment_status_label
    return "対象外" unless credit_card?
    return PAYMENT_STATUSES[payment_status] if payment_paid? || payment_failed?
    return "カード未登録" unless card_registered?
    return "与信済み" if card_authorized_at.present?

    "カード登録済み"
  end

  # カード登録を開始できる状態か（画面の操作出し分けとサービスのガードで共通）。
  # キーの有無は含めない（未設定時は画面で無効表示し、サービス側でも弾く）
  def card_registration_required?
    credit_card? && !card_registered? && !payment_paid? && !cancelled?
  end

  # カード登録できない理由（画面・サービスのエラー文言の正）。登録できる場合は nil
  def card_registration_unavailable_reason
    return "支払い方法がクレジットカードの注文だけカードを登録できます" unless credit_card?
    return "この注文は決済済みです" if payment_paid?
    return "キャンセルされた注文はカードを登録できません" if cancelled?
    return "カードは登録済みです" if card_registered?

    nil
  end

  # すべての履行が完了したか（バッチ決済の前提）
  def fully_fulfilled?
    return false unless FULFILLED_STATUSES.include?(status)
    return false if ticket_issued? && !has_ticket_lines?
    return false if has_ticket_lines? && !tickets_issued?

    true
  end

  # バッチで決済できる状態か（サービスのガードと対象抽出で共通）
  def card_chargeable?
    credit_card? && card_registered? && payment_unpaid? && fully_fulfilled? &&
      priced? && total_amount >= MINIMUM_CHARGE_AMOUNT
  end

  # 決済できない理由（バッチ詳細・サービスのエラー文言の正）。決済できる場合は nil
  def card_charge_unavailable_reason
    return "支払い方法がクレジットカードの注文だけ決済できます" unless credit_card?
    return "この注文は決済済みです" if payment_paid?
    return "この注文は決済失敗のため再決済しません" if payment_failed?
    return "カードが未登録のため決済できません" unless card_registered?
    return "全ての履行が完了していないため決済できません" unless fully_fulfilled?
    return "金額が未確定のため決済できません" unless priced?
    return "決済金額が#{MINIMUM_CHARGE_AMOUNT}円未満のため決済できません" if total_amount < MINIMUM_CHARGE_AMOUNT

    nil
  end

  # カード登録セッションを作成済みとして記録する
  # （Payments::CardRegistrationCheckout から）
  def record_setup_session!(session_id)
    update!(stripe_setup_session_id: session_id)
  end

  # カード登録の完了を反映する（保存先は Stripe Customer / PaymentMethod で、
  # カード情報自体はこのシステムに持たない）
  def record_card_registration!(customer_id:, payment_method_id:)
    update!(stripe_customer_id: customer_id,
            stripe_payment_method_id: payment_method_id,
            stripe_setup_session_id: nil)
  end

  # 1円与信の成功を記録する
  def record_card_authorized!
    update!(card_authorized_at: Time.current)
  end

  # 決済成功を反映し、入金データを作る。金額が注文金額と一致した場合だけ
  # 決済済みにし、一致しなければ何もしない（金額の取り違えで決済済みに
  # しない）。既に決済済みなら何もしない（Webhook の再送・バッチの
  # 二重実行に耐える）。反映できたら true、金額不一致・対象外なら false
  def mark_card_payment_paid!(amount:, payment_intent_id: nil)
    transaction do
      lock!
      return true if payment_paid?
      return false unless credit_card? && priced? && amount == total_amount

      now = Time.current
      update!(payment_status: :paid, paid_amount: amount, paid_at: now,
              stripe_payment_intent_id: payment_intent_id.presence || stripe_payment_intent_id)
      # 入金データは入金済みのみ。注文ごとに1件（unique 制約でも担保）
      order_payment || create_order_payment!(
        payment_method: payment_method, amount: amount, received_at: now,
        stripe_payment_intent_id: payment_intent_id.presence || stripe_payment_intent_id
      )
      true
    end
  end

  # 決済失敗を反映する。決済済みは上書きしない。入金データは作らない
  def mark_card_payment_failed!
    transaction do
      lock!
      return false if payment_paid?

      update!(payment_status: :failed)
      true
    end
  end

  private

  def payment_method_change_clears_card?
    persisted? && !payment_paid? && will_save_change_to_payment_method?
  end

  def clear_card_on_payment_method_change
    self.stripe_setup_session_id = nil
    self.payment_status = "unpaid"
    return if credit_card?

    self.stripe_customer_id = nil
    self.stripe_payment_method_id = nil
    self.card_authorized_at = nil
  end

  # 決済済み注文の金額条件（支払い方法・使用ポイント）は変えられない。
  # 明細の変更は編集可否（editable?）と update_with_lines のガードで止める
  def payment_terms_unchanged_when_paid
    return unless payment_status_was == "paid"
    return unless will_save_change_to_payment_method? || will_save_change_to_used_points?

    errors.add(:base, "決済済みの注文は支払い方法・使用ポイントを変更できません")
  end
end
