import { Head, router, usePage } from '@inertiajs/react'
import ShipmentView, { ShipmentData } from './shipmentView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 通信（出庫確定）とエラー取得を担当し、描画は View に委ねる
export default function OrderShipment({ shipment }: { shipment: ShipmentData }) {
  const { errors } = usePage().props as unknown as { errors: Record<string, string> }

  const ship = () => {
    confirmAction('この箱の出庫を確定しますか？在庫が減ります。', () =>
      router.post(`/shipment_boxes/${shipment.id}/ship`),
    )
  }

  return (
    <>
      <Head title="出庫登録" />
      <ShipmentView shipment={shipment} baseError={errors.base} onShip={ship} />
    </>
  )
}
