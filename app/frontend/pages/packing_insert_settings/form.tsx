import { useMasterForm } from '../../lib/useMasterForm'
import { useNestedItems } from '../../lib/useNestedItems'
import PackingInsertSettingFormView from './formView'
import type {
  PackingInsertSettingFormData,
  PackingInsertSettingFormOptions,
  PackingInsertSettingItemForm,
} from './form/types'

export default function PackingInsertSettingForm({
  initial,
  options,
  url,
  method,
  submitLabel,
}: {
  initial: PackingInsertSettingFormData
  options: PackingInsertSettingFormOptions
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, setData, errors, processing, submit, onFieldChange } = useMasterForm(
    initial,
    url,
    method,
  )
  const { onItemChange, onAddItem, onRemoveItem } = useNestedItems<PackingInsertSettingItemForm>(
    data.items_attributes,
    (items) => setData('items_attributes', items),
    () => ({ product_registry_id: '', quantity: 1, _destroy: false }),
  )

  const onTargetTypeChange = (target_type: string) => {
    setData((current) => ({
      ...current,
      target_type,
      product_id: '',
      product_plan_id: '',
      customer_id: '',
    }))
  }

  return (
    <PackingInsertSettingFormView
      data={data}
      errors={errors}
      options={options}
      processing={processing}
      submitLabel={submitLabel}
      onFieldChange={onFieldChange}
      onTargetTypeChange={onTargetTypeChange}
      onItemChange={onItemChange}
      onAddItem={onAddItem}
      onRemoveItem={onRemoveItem}
      onSubmit={submit}
    />
  )
}
