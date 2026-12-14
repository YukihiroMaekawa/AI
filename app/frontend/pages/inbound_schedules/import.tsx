import { Head, useForm } from '@inertiajs/react'
import CsvImportView from '../../components/CsvImportView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は共通 View に委ねる
export default function InboundScheduleImport({ limits_text }: { limits_text: string }) {
  const { data, setData, post, processing, errors } = useForm<{ file: File | null }>({ file: null })

  return (
    <>
      <Head title="入庫予定CSV取り込み" />
      <CsvImportView
        title="入庫予定CSV取り込み"
        columnsText="CSVの列: schedule_number, supplier_code, warehouse_code, scheduled_date, product_code, quantity（同じ入庫予定番号の行は1件に集約されます）"
        limitsText={limits_text}
        templateUrl="/inbound_schedules/template"
        backUrl="/inbound_schedules"
        backLabel="入庫予定一覧に戻る"
        file={data.file}
        fileError={errors.file}
        processing={processing}
        onFileChange={(file) => setData('file', file)}
        onSubmit={() => post('/inbound_schedules/import')}
      />
    </>
  )
}
