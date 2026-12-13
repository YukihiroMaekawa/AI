# frozen_string_literal: true

# 監査ログの記録文脈（リクエスト／ジョブ単位）。
# AuditLogging（画面・API）と BatchJob（バッチ）が文脈を設定し、
# AuditLoggable（モデル層の変更捕捉）が文脈を読んで変更行を書く。
# 文脈が無い場所（コンソール、サービス単体の呼び出し等）では記録しない。
# これにより「記録は入口の文脈の中でのみ行う」ことを保証する。
class AuditContext < ActiveSupport::CurrentAttributes
  attribute :channel        # screen / api / batch / webhook
  attribute :ip_address     # リクエスト時のみ
  attribute :feature        # 入口の機能キー（画面・API の変更行はこちらを優先）
  attribute :action         # 入口の操作キー
  attribute :http_method
  attribute :path
  attribute :details, default: {}  # 全行へ引き継ぐ付帯情報（バッチIDなど）
  attribute :change_count, default: 0  # 文脈内で書かれた変更行の数
  attribute :disabled, default: false  # 監査ログ画面自身など、記録対象外の文脈
  attribute :user  # 操作ユーザー（画面ログイン時。API・バッチは nil）
  attribute :result_override  # 結果判定の上書き（ログイン失敗など、リダイレクトでも失敗の操作）

  # 変更行が1件書かれたことを数える（リクエスト行の要否判定に使う）
  def self.count_change!
    self.change_count = change_count.to_i + 1
  end

  def self.active?
    !disabled && channel.present?
  end
end
