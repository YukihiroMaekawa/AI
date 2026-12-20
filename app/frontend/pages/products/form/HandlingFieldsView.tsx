import { Checkbox } from '@mantine/core'
import { errText } from '../../../lib/format'
import type { FormErrors, ProductRegistryForm } from './types'

// プレゼンテーションコンポーネント: 商品戸籍の取扱チェック群を描画する。
export default function HandlingFieldsView({
  registry,
  errors,
  onRegistryChange,
}: {
  registry: ProductRegistryForm
  errors: FormErrors
  onRegistryChange: (patch: Partial<ProductRegistryForm>) => void
}) {
  const registryError = (field: string) =>
    errText(errors[`product_variants.product_registry.${field}`])

  return (
    <>
      <Checkbox
        label="クーポン対象"
        description="この販売用商品CDにクーポンを紐付けできます"
        checked={registry.coupon}
        onChange={(e) => onRegistryChange({ coupon: e.currentTarget.checked })}
        error={registryError('coupon')}
      />
      {!registry.artist_ticket && (
        <Checkbox
          label="定期配送可"
          description="このSKUを定期配送の対象にできます"
          checked={registry.subscription_delivery}
          onChange={(e) => onRegistryChange({ subscription_delivery: e.currentTarget.checked })}
          error={registryError('subscription_delivery')}
        />
      )}
      {!registry.artist_ticket && (
        <Checkbox
          label="同梱物"
          description="同梱物設定で注文に追加できる戸籍です。在庫管理・容積計算の対象外です"
          checked={registry.insert_item}
          onChange={(e) => onRegistryChange({ insert_item: e.currentTarget.checked })}
          error={registryError('insert_item')}
        />
      )}
      {!registry.artist_ticket && (
        <Checkbox
          label="メール便対応"
          checked={registry.mail_delivery}
          onChange={(e) => onRegistryChange({ mail_delivery: e.currentTarget.checked })}
        />
      )}
      {!registry.artist_ticket && (
        <Checkbox
          label="クール便が必要"
          description="メール便対応とは同時に設定できません"
          checked={registry.cool_delivery}
          onChange={(e) => onRegistryChange({ cool_delivery: e.currentTarget.checked })}
          error={registryError('cool_delivery')}
        />
      )}
      {!registry.artist_ticket && (
        <Checkbox
          label="割れ物"
          description="伝票に「割れ物」と表示します（同梱ルールには影響しません）"
          checked={registry.fragile}
          onChange={(e) => onRegistryChange({ fragile: e.currentTarget.checked })}
        />
      )}
      {!registry.artist_ticket && (
        <Checkbox
          label="危険物"
          description="通常品と同梱せず、危険物同士だけで箱を作ります。伝票にも表示します"
          checked={registry.hazardous}
          onChange={(e) => onRegistryChange({ hazardous: e.currentTarget.checked })}
        />
      )}
    </>
  )
}
