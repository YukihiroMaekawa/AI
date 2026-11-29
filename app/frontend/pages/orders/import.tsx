import { Head, useForm } from '@inertiajs/react'
import OrderImportView, { ImportResult } from './importView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function OrderImport({ result }: { result: ImportResult }) {
  const { data, setData, post, processing, errors } = useForm<{ file: File | null }>({ file: null })

  return (
    <>
      <Head title="注文CSV取り込み" />
      <OrderImportView
        result={result}
        file={data.file}
        fileError={errors.file}
        processing={processing}
        onFileChange={(file) => setData('file', file)}
        onSubmit={() => post('/orders/import')}
      />
    </>
  )
}
