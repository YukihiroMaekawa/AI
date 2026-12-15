# frozen_string_literal: true

# 顧客ポイントの名前空間。残高増減と台帳記録は操作ごとの
# 実行クラス（.call）が担い、呼び出し側はそちらを直接呼ぶ:
# - 利用: Redeem / RecordRedemption
# - 未出荷中の使用ポイント変更の差分精算: AdjustRedemption
# - 返還: Refund、付与: Earn、失効: ExpireOverdue、手動増減: Adjust
# - 返品時の付与取消・復元: ReconcileReturnRevocation
# ロット操作（付与・FEFO消費・残高整合）は Lots が担う。
#
# 返品で付与を取り消す際、残高が不足した分はマイナス残高にせず
# point_revocation_debt（未回収分）に残し、将来の付与・返還・
# 手動追加から相殺する。
#
# お金に準ずる値のため、すべての増減で顧客行をロックしてから
# 残高を確認・更新し、台帳（PointTransaction）を同じトランザクションで残す。
# 付与・返還は注文側の処理済み日時と台帳の一意制約で二重実行を防ぐ。
#
# 有効期限は付与単位（PointLot）で持つ。付与・手動追加は
# その日から6か月有効なロットを作り、利用・手動削減は期限の早い
# ロットから消費する（FEFO）。利用時の消費内訳
# （PointLotConsumption）を記録し、返還時は元のロットへ戻すため
# 期限は延びない（期限切れ分だけ短い猶予ロットになる）。
# 期限を過ぎた残りは失効バッチ
# （Customers::PointExpirer）で引くほか、各操作の冒頭でも遅延失効させるため、
# バッチ未実行でも期限切れポイントは使えない。
# 残高（customers.point_balance）はロットの残り合計と常に一致させる。
class Customers::CustomerPoints
  # 手動調整の入力エラー（画面ではメッセージをそのまま表示する）
  class InvalidAdjustment < StandardError; end
  # 手動削減が残高を超えた
  class ExceedsBalance < StandardError; end

  # 手動調整の方向（増やす・減らす）
  ADJUST_DIRECTIONS = %w[increase decrease].freeze
end
