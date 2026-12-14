import { Head } from '@inertiajs/react'
import { usePageErrors } from '../../lib/usePageErrors'
import { errText } from '../../lib/format'
import { useMasterForm } from '../../lib/useMasterForm'
import { confirmAction } from '../../lib/confirm'
import ShipmentReturnNewView, { ReturnBoxInfo, ReturnReasonOption } from './newView'

// コンテナコンポーネント: useForm による状態と送信を担当し、描画は View に委ねる
export default function ShipmentReturnNew({
  box,
  return_reasons,
}: {
  box: ReturnBoxInfo
  return_reasons: ReturnReasonOption[]
}) {
  const errors = usePageErrors()
  const { data, processing, submit, onFieldChange } = useMasterForm(
    { return_reason_id: '' },
    `/shipment_boxes/${box.id}/return`,
    'post',
  )

  const handleSubmit = () => {
    confirmAction(
      `伝票番号 ${box.slip_number} の箱（全${box.total_quantity}個）を返品として登録しますか？在庫はまだ戻りません（戻す場合は返品履歴から在庫戻しを行います）。`,
      submit,
    )
  }

  return (
    <>
      <Head title="返品登録" />
      <ShipmentReturnNewView
        box={box}
        returnReasons={return_reasons}
        data={data}
        baseError={errText(errors.base)}
        processing={processing}
        onFieldChange={onFieldChange}
        onSubmit={handleSubmit}
      />
    </>
  )
}
