import { Head, useForm } from '@inertiajs/react'
import StockNewView, { StockFormData, StockOption } from './newView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function StockNew({
  stock,
  products,
  shelves,
}: {
  stock: StockFormData
  products: StockOption[]
  shelves: StockOption[]
}) {
  const { data, setData, post, processing, errors } = useForm(stock)

  return (
    <>
      <Head title="在庫登録" />
      <StockNewView
        data={data}
        errors={errors}
        processing={processing}
        products={products}
        shelves={shelves}
        onFieldChange={(field, value) => setData(field, value as StockFormData[typeof field])}
        onSubmit={() => post('/stocks')}
      />
    </>
  )
}
