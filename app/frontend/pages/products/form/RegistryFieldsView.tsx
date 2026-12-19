import { NativeSelect, NumberInput, TextInput } from '@mantine/core'
import { errText } from '../../../lib/format'
import { selectOptions } from '../../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../../types'
import type { FormErrors, ProductRegistryForm, ProductVariantForm } from './types'

// プレゼンテーションコンポーネント: 商品戸籍（SKU単位属性）の入力欄を描画する。
// 容積率の上限と1箱あたり個数はサーバーが渡した値だけを表示し、計算しない。
export default function RegistryFieldsView({
  registry,
  unitsPerBox,
  errors,
  packingTypes,
  packagingSizes,
  suppliers,
  boxCapacity,
  onRegistryChange,
}: {
  registry: ProductRegistryForm
  unitsPerBox: ProductVariantForm['units_per_box']
  errors: FormErrors
  packingTypes: ValueOption[]
  packagingSizes: ValueOption[]
  suppliers: LabeledOption[]
  boxCapacity: number
  onRegistryChange: (patch: Partial<ProductRegistryForm>) => void
}) {
  const registryError = (field: string) =>
    errText(errors[`product_variants.product_registry.${field}`])

  return (
    <>
      <TextInput
        label="カテゴリ"
        value={registry.category}
        onChange={(e) => onRegistryChange({ category: e.target.value })}
        error={registryError('category')}
      />
      <NumberInput
        label="重量（g）"
        min={1}
        step={1}
        value={registry.weight_grams === '' ? '' : Number(registry.weight_grams)}
        onChange={(value) => onRegistryChange({ weight_grams: value === '' ? '' : Number(value) })}
        error={registryError('weight_grams')}
      />
      <NativeSelect
        label="梱包区分"
        value={registry.packing_type}
        onChange={(e) => onRegistryChange({ packing_type: e.target.value })}
        data={packingTypes}
        error={registryError('packing_type')}
      />
      <NativeSelect
        label="梱包サイズ区分"
        value={String(registry.packaging_size)}
        onChange={(e) => onRegistryChange({ packaging_size: Number(e.target.value) })}
        data={packagingSizes}
        error={registryError('packaging_size')}
      />
      <NumberInput
        label={`容積率（箱の容量${boxCapacity}に対する1個の割合、1〜${boxCapacity}）`}
        description={
          unitsPerBox
            ? `保存済みの容積率では1箱に${unitsPerBox}個まで入ります`
            : '未設定の場合は空欄'
        }
        min={1}
        max={boxCapacity}
        step={1}
        value={registry.volume_rate === '' ? '' : Number(registry.volume_rate)}
        onChange={(value) => onRegistryChange({ volume_rate: value === '' ? '' : Number(value) })}
        error={registryError('volume_rate')}
      />
      <NumberInput
        label="在庫下限数"
        description="SKU単位です。未設定の場合は空欄。全倉庫の未引当数がこの数を下回るとアラートを表示します"
        min={0}
        step={1}
        value={registry.low_stock_threshold === '' ? '' : Number(registry.low_stock_threshold)}
        onChange={(value) =>
          onRegistryChange({
            low_stock_threshold: value === '' ? '' : Number(value),
          })
        }
        error={registryError('low_stock_threshold')}
      />
      <NativeSelect
        label="既定仕入先"
        description="発注時にSKUを選ぶと発注先へ自動補完されます（未設定でも可）"
        value={registry.default_supplier_id}
        onChange={(e) => onRegistryChange({ default_supplier_id: e.target.value })}
        data={selectOptions(suppliers, '未設定')}
        error={registryError('default_supplier_id')}
      />
    </>
  )
}
