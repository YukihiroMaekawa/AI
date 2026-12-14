# frozen_string_literal: true

# AIアシスタントが提案した業務操作。AI自身は実行せず、画面で
# ユーザーが確認ダイアログで承認したときだけ AiAssistant::OperationExecutor
# が実行する。対象は取り消し可能な操作に絞り（引当・引当取消・
# 箱割り・箱割り取消）、削除・出庫・キャンセルは扱わない。
# 提案・実行には対応する画面（在庫引当／箱割り）の権限も必要。
class AiOperationProposal < ApplicationRecord
  include AuditLoggable
  include HasLabels

  KINDS = {
    "allocate_order" => "注文を引当",
    "release_allocation" => "引当取消",
    "pack_order" => "箱割り",
    "unpack_order" => "箱割り取消"
  }.freeze

  STATUSES = {
    "pending" => "確認待ち",
    "executed" => "実行済み",
    "rejected" => "却下",
    "failed" => "実行失敗"
  }.freeze

  has_label :kind
  has_label :status

  belongs_to :ai_message

  validates :kind, presence: true, inclusion: { in: KINDS.keys }
  validates :order_number, presence: true
  validates :summary, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES.keys }

  def pending?
    status == "pending"
  end
end
