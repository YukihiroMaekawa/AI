# frozen_string_literal: true

# 請求管理（仕入先への支払い）の名前空間とエラー定義。実行は配下の
# 実行クラス（.call）を呼び出し側が直接呼ぶ:
# - 発行: PaymentNoticeIssuer、取消: PaymentNoticeCanceller
module Billing
  # 締め日がまだ来ていない発行、発行済みではない支払い通知の取消など、
  # 業務ルールで止める場合に raise する（文言はそのまま画面に出す）
  class InvalidOperation < StandardError; end
end
