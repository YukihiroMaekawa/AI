import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { confirmAction } from '../../lib/confirm'
import type { Pagination } from '../../types'
import PackingInsertSettingsIndexView, { PackingInsertSetting } from './indexView'

export default function PackingInsertSettingsIndex({
  packing_insert_settings,
  pagination,
}: {
  packing_insert_settings: PackingInsertSetting[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('packing_insert_settings')

  const destroy = (setting: PackingInsertSetting) => {
    confirmAction('この同梱物設定を削除しますか？', () =>
      router.delete(`/packing_insert_settings/${setting.id}`),
    )
  }

  return (
    <>
      <Head title="同梱物設定" />
      <PackingInsertSettingsIndexView
        permissions={permissions}
        settings={packing_insert_settings}
        pagination={pagination}
        onDelete={destroy}
        onPageChange={(page) => router.get('/packing_insert_settings', { page })}
      />
    </>
  )
}
