import { Head } from '@inertiajs/react'
import { useMasterForm } from '../../lib/useMasterForm'
import { confirmAction } from '../../lib/confirm'
import StockDisposalNewView, { DisposalReasonOption, DisposalStockInfo } from './newView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function StockDisposalNew({
  stock,
  disposal_reasons,
}: {
  stock: DisposalStockInfo
  disposal_reasons: DisposalReasonOption[]
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(
    { disposal_reason_id: '', quantity: 1 },
    `/stocks/${stock.id}/disposal`,
    'post',
  )

  const handleSubmit = () => {
    confirmAction(`${data.quantity} 個を廃棄しますか？廃棄すると在庫から差し引かれます。`, submit)
  }

  return (
    <>
      <Head title="在庫廃棄" />
      <StockDisposalNewView
        stock={stock}
        disposalReasons={disposal_reasons}
        data={data}
        errors={errors}
        processing={processing}
        onFieldChange={onFieldChange}
        onSubmit={handleSubmit}
      />
    </>
  )
}
