# frozen_string_literal: true

# 業務操作の「提案」ツール。AI自身は実行せず、検証を通った提案を
# 回答に添えて返し、画面の確認ダイアログでユーザーが承認したときだけ
# AiAssistant::OperationExecutor が実行する。対象は取り消し可能な
# 引当・引当取消・箱割り・箱割り取消のみ（削除・出庫は提案できない）。
class AiAssistant::Tools::ProposeOperation < AiAssistant::Tools::Base
  def self.definition
    {
      name: "propose_operation",
      description: "業務操作を提案する（実行はしない。ユーザーが画面で確認して承認したときだけ実行される）。" \
                   "提案できるのは allocate_order=注文の引当, release_allocation=引当取消, " \
                   "pack_order=箱割り, unpack_order=箱割り取消 のみ。" \
                   "削除・出庫・注文キャンセルは提案できないので、画面を案内すること",
      parameters: {
        type: "OBJECT",
        properties: {
          kind: { type: "STRING",
                  description: "操作の種類（allocate_order / release_allocation / " \
                               "pack_order / unpack_order）" },
          order_number: { type: "STRING", description: "対象の注文番号" },
          warehouse_code: { type: "STRING",
                            description: "引当先の倉庫コード（allocate_order のとき。倉庫が1つだけなら省略可）" }
        }
      }
    }
  end

  def call
    validated = AiAssistant::OperationExecutor.validate!(
      kind: args["kind"].to_s, order_number: args["order_number"],
      warehouse_code: args["warehouse_code"], user: user
    )
    {
      proposal: {
        kind: args["kind"].to_s,
        order_number: validated[:order].order_number,
        warehouse_code: validated[:warehouse]&.code,
        summary: validated[:summary]
      },
      note: "まだ実行されていません。ユーザーが画面の確認ダイアログで承認すると実行されます。" \
            "回答では提案内容と、承認が必要なことを伝えてください"
    }
  rescue AiAssistant::OperationExecutor::InvalidOperation => e
    { error: e.message }
  end
end
