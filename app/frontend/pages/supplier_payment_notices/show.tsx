import { Head, router } from '@inertiajs/react'
import SupplierPaymentNoticeShowView, { SupplierPaymentNoticeDetail } from './showView'
import { confirmAction } from '../../lib/confirm'
import { usePageErrors } from '../../lib/usePageErrors'
import { useScreenPermissions } from '../../lib/useScreenPermissions'

// コンテナコンポーネント: 取消の通信を担当し、描画は View に委ねる
export default function SupplierPaymentNoticeShow({
  notice,
}: {
  notice: SupplierPaymentNoticeDetail
}) {
  const permissions = useScreenPermissions('supplier_payment_notices')
  const errors = usePageErrors()

  const cancel = () => {
    confirmAction('支払い通知を取り消しますか？取消後は同じ締め日で再発行できます。', () =>
      router.post(`/supplier_payment_notices/${notice.id}/cancel`),
    )
  }

  return (
    <>
      <Head title={`支払い通知 ${notice.number}`} />
      <SupplierPaymentNoticeShowView
        permissions={permissions}
        notice={notice}
        errors={errors}
        onCancel={cancel}
      />
    </>
  )
}
