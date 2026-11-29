import { Head } from '@inertiajs/react'
import DeliverySlipView, { Slip } from './deliverySlipView'

// コンテナコンポーネント: props の受け渡しを担当し、描画は View に委ねる
export default function DeliverySlip({ slip }: { slip: Slip }) {
  return (
    <>
      <Head title="配送伝票" />
      <DeliverySlipView slip={slip} />
    </>
  )
}
