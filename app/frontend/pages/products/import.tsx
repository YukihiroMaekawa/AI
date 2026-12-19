import { Head, useForm } from '@inertiajs/react'
import CsvImportView from '../../components/CsvImportView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は共通 View に委ねる
export default function ProductImport({ limits_text }: { limits_text: string }) {
  const { data, setData, post, processing, errors } = useForm<{ file: File | null }>({ file: null })

  return (
    <>
      <Head title="商品CSV取り込み" />
      <CsvImportView
        title="商品CSV取り込み"
        columnsText="CSVの列: product_code, product_name, product_plan_code, product_plan_name, sales_start_on, sales_end_on, sales_code, sku, color, size, price, tax_rate, category, weight_grams, packing_type, mail_delivery, cool_delivery, hazardous, fragile, volume_rate, low_stock_threshold, default_supplier_code, coupon（1行が商品特性1件で、同じ商品コードの行は1つの商品にまとまります。既存の商品コードは更新、無いものは新規登録します。特性は販売用商品CDまたはSKUで既存特性に一致すれば更新し、CSVに無い既存特性は削除しません。真偽値の列は true/false で指定します。商品画像は対象外です）"
        limitsText={limits_text}
        templateUrl="/products/template"
        backUrl="/products"
        backLabel="商品マスターに戻る"
        file={data.file}
        fileError={errors.file}
        processing={processing}
        onFileChange={(file) => setData('file', file)}
        onSubmit={() => post('/products/import')}
      />
    </>
  )
}
