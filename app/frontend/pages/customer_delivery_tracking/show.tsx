import { Head, router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'
import CustomerDeliveryTrackingShowView, { type DeliveryTracking } from './showView'

export default function CustomerDeliveryTrackingShow({
  order_number,
  search_performed,
  tracking,
}: {
  order_number: string
  search_performed: boolean
  tracking: DeliveryTracking | null
}) {
  const [orderNumber, setOrderNumber] = useState(order_number)

  const search = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    router.get('/customer_delivery_tracking', { order_number: orderNumber })
  }

  return (
    <>
      <Head title="顧客向け配送状況" />
      <CustomerDeliveryTrackingShowView
        orderNumber={orderNumber}
        searchPerformed={search_performed}
        tracking={tracking}
        onOrderNumberChange={setOrderNumber}
        onSearch={search}
      />
    </>
  )
}
