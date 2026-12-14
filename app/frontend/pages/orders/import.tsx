import { Head, useForm } from '@inertiajs/react'
import CsvImportView from '../../components/CsvImportView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は共通 View に委ねる
export default function OrderImport({ limits_text }: { limits_text: string }) {
  const { data, setData, post, processing, errors } = useForm<{ file: File | null }>({ file: null })

  return (
    <>
      <Head title="注文CSV取り込み" />
      <CsvImportView
        title="注文CSV取り込み"
        columnsText="CSVの列: order_number, customer_code, used_points, product_code, quantity, recipient_name, recipient_address, recipient_phone, delivery_date（顧客コードは必須、使用ポイントは登録時に残高から引きます。ステータスは指定できず、取り込んだ注文はすべて未出荷で登録されます）"
        limitsText={limits_text}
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
