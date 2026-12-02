import { Head, useForm } from '@inertiajs/react'
import CsvImportView from '../../components/CsvImportView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は共通 View に委ねる
export default function OrderImport() {
  const { data, setData, post, processing, errors } = useForm<{ file: File | null }>({ file: null })

  return (
    <>
      <Head title="注文CSV取り込み" />
      <CsvImportView
        title="注文CSV取り込み"
        columnsText="CSVの列: order_number, product_code, quantity, recipient_name, recipient_address, recipient_phone, delivery_date（ステータスは指定できず、取り込んだ注文はすべて未出荷で登録されます）"
        templateUrl="/orders/template"
        backUrl="/orders"
        backLabel="注文一覧に戻る"
        file={data.file}
        fileError={errors.file}
        processing={processing}
        onFileChange={(file) => setData('file', file)}
        onSubmit={() => post('/orders/import')}
      />
    </>
  )
}
