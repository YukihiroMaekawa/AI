import { Head } from '@inertiajs/react'
import { useMasterForm } from '../../lib/useMasterForm'
import StockEditView from './editView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function StockEdit({
  stock,
}: {
  stock: {
    id: number
    product_label: string
    shelf_label: string
    lot_number: string
    expiry_date: string
    quantity: number
    allocated_quantity: number
    expired_quantity: number
  }
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(
    { quantity: stock.quantity, expiry_date: stock.expiry_date },
    `/stocks/${stock.id}`,
    'patch',
  )

  return (
    <>
      <Head title="在庫数量編集" />
      <StockEditView
        stock={stock}
        quantity={data.quantity}
        expiryDate={data.expiry_date}
        error={errors.quantity}
        expiryError={errors.expiry_date}
        processing={processing}
        onQuantityChange={(value) => onFieldChange('quantity', value)}
        onExpiryDateChange={(value) => onFieldChange('expiry_date', value)}
        onSubmit={submit}
      />
    </>
  )
}
