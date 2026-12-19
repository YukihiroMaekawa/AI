import { useMasterForm } from '../../lib/useMasterForm'
import { useNestedItems } from '../../lib/useNestedItems'
import SupplierFormView, { PaymentDestinationForm, SupplierFormData } from './formView'
import type { ValueOption } from '../../types'

export type { SupplierFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信、支払い先の
// ネスト状態操作（useNestedItems）を担当し、描画は View に委ねる
export default function SupplierForm({
  initial,
  closingDayOptions,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: SupplierFormData
  closingDayOptions: ValueOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, errors, processing, submit, onFieldChange } = useMasterForm(
    initial,
    url,
    method,
  )

  const {
    onItemChange: onDestinationChange,
    onAddItem: onAddDestination,
    onRemoveItem: onRemoveDestination,
  } = useNestedItems<PaymentDestinationForm>(
    data.payment_destinations_attributes,
    (destinations) => setData('payment_destinations_attributes', destinations),
    () => ({ currency: 'USDT', address: '' }),
  )

  return (
    <SupplierFormView
      data={data}
      closingDayOptions={closingDayOptions}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onDestinationChange={onDestinationChange}
      onAddDestination={onAddDestination}
      onRemoveDestination={onRemoveDestination}
      onSubmit={submit}
    />
  )
}
