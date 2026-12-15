import { useMasterForm } from '../../lib/useMasterForm'
import SupplierFormView, { PaymentDestinationForm, SupplierFormData } from './formView'

export type { SupplierFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function SupplierForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
  currencies,
}: {
  initial: SupplierFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
  currencies: string[]
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  const onDestinationsChange = (destinations: PaymentDestinationForm[]) => {
    onFieldChange('payment_destinations_attributes', destinations as never)
  }

  return (
    <SupplierFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      currencies={currencies}
      onFieldChange={onFieldChange}
      onDestinationsChange={onDestinationsChange}
      onSubmit={submit}
    />
  )
}
