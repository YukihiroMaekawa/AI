import { Head } from '@inertiajs/react'
import { useMasterForm } from '../../lib/useMasterForm'
import StockNewView, { StockFormData, StockOption } from './newView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function StockNew({
  stock,
  product_variants: productVariants,
  shelves,
}: {
  stock: StockFormData
  product_variants: StockOption[]
  shelves: StockOption[]
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(
    stock,
    '/stocks',
    'post',
  )

  return (
    <>
      <Head title="在庫登録" />
      <StockNewView
        data={data}
        errors={errors}
        processing={processing}
        productVariants={productVariants}
        shelves={shelves}
        onFieldChange={onFieldChange}
        onSubmit={submit}
      />
    </>
  )
}
