import { Head, useForm } from '@inertiajs/react'
import StockEditView from './editView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function StockEdit({
  stock,
}: {
  stock: {
    id: number
    product_label: string
    shelf_label: string
    quantity: number
    allocated_quantity: number
  }
}) {
  const { data, setData, patch, processing, errors } = useForm({ quantity: stock.quantity })

  return (
    <>
      <Head title="在庫数量編集" />
      <StockEditView
        stock={stock}
        quantity={data.quantity}
        error={errors.quantity}
        processing={processing}
        onQuantityChange={(value) => setData('quantity', value)}
        onSubmit={() => patch(`/stocks/${stock.id}`)}
      />
    </>
  )
}
