# frozen_string_literal: true

# 明細を持つヘッダーモデル（注文・入庫予定）の共通骨格。
# 明細の組み立て・全件作り直し更新・合計個数と、「明細を1件以上持つ」検証、
# 特定ステータスの間は内容を変更できないガードを提供する。
# 対象モデルはクラス属性で差分を宣言する:
# - lines_association: 明細の関連名（:order_lines / :inbound_schedule_lines）
# - locked_statuses: 変更を禁止するステータス（文字列の配列）
# - locked_message: ガード抵触時のエラーメッセージ
# 明細差し替え後に固有の処理が必要な場合は after_lines_replaced を
# オーバーライドする（注文の Webhook 発火保証など）。
module HasLines
  extend ActiveSupport::Concern

  included do
    class_attribute :lines_association, :locked_statuses, :locked_message

    validate :must_have_lines
    validate :not_editable_when_locked, on: :update
  end

  # 明細パラメータ（正規化済みの [{ product_id:, quantity: }, ...]）から
  # 明細を組み立てる（保存はしない）
  def build_lines(lines)
    lines.each { |line| lines_collection.build(line) }
  end

  # ヘッダーと明細をまとめて更新する（明細は全て作り直す）。
  # 検証エラー時は ActiveRecord::RecordInvalid を raise する
  def update_with_lines(attributes, lines)
    transaction do
      assign_attributes(attributes)
      lines_collection.destroy_all
      build_lines(lines)
      save!
      after_lines_replaced
    end
  end

  # 明細の合計個数
  def total_quantity
    lines_collection.sum(&:quantity)
  end

  private

  def lines_collection
    public_send(self.class.lines_association)
  end

  # 明細差し替え後のフック（既定では何もしない）
  def after_lines_replaced
  end

  def must_have_lines
    errors.add(self.class.lines_association, "を1件以上入力してください") if lines_collection.empty?
  end

  # ロック対象ステータスの間は内容を変更できない（ステータス遷移は除く）。
  # 変更したい場合は先に状態を戻す操作（引当取消・入庫取消など）を行う。
  def not_editable_when_locked
    return unless self.class.locked_statuses.include?(status_was) && status == status_was

    header_changed = (changes.keys - %w[updated_at]).any?
    lines_changed = lines_collection.any? { |line| line.new_record? || line.marked_for_destruction? }
    return unless header_changed || lines_changed

    errors.add(:base, self.class.locked_message)
  end
end
