import { Checkbox, TextInput } from '@mantine/core'
import SearchPanel from '../../../components/SearchPanel'
import type { ProductFilters } from './types'

// プレゼンテーションコンポーネント: 商品一覧の検索条件入力を描画する
export default function ProductSearchView({
  form,
  onFormChange,
  onSearch,
}: {
  form: ProductFilters
  onFormChange: (form: ProductFilters) => void
  onSearch: () => void
}) {
  return (
    <SearchPanel onSearch={onSearch}>
      <TextInput
        label="商品コード・販売用商品CD・SKU"
        value={form.code}
        onChange={(e) => onFormChange({ ...form, code: e.target.value })}
      />
      <TextInput
        label="商品名"
        value={form.name}
        onChange={(e) => onFormChange({ ...form, name: e.target.value })}
      />
      <TextInput
        label="カテゴリ"
        value={form.category}
        onChange={(e) => onFormChange({ ...form, category: e.target.value })}
      />
      <Checkbox
        label="割れ物のみ"
        checked={form.fragile === '1'}
        onChange={(e) => onFormChange({ ...form, fragile: e.currentTarget.checked ? '1' : '' })}
      />
      <Checkbox
        label="危険物のみ"
        checked={form.hazardous === '1'}
        onChange={(e) => onFormChange({ ...form, hazardous: e.currentTarget.checked ? '1' : '' })}
      />
      <Checkbox
        label="クーポン対象のみ"
        checked={form.coupon === '1'}
        onChange={(e) => onFormChange({ ...form, coupon: e.currentTarget.checked ? '1' : '' })}
      />
    </SearchPanel>
  )
}
