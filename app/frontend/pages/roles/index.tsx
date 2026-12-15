import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { usePageErrors } from '../../lib/usePageErrors'
import RolesIndexView, { RoleFilters, RoleRow } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { errText } from '../../lib/format'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信を担当し、描画は View に委ねる
export default function RolesIndex({
  roles,
  pagination,
  filters,
}: {
  roles: RoleRow[]
  pagination: Pagination
  filters: RoleFilters
}) {
  const permissions = useScreenPermissions('roles')
  const { form, setForm, search, movePage } = useListSearch('/roles', filters)
  const errors = usePageErrors()

  const destroy = (role: RoleRow) => {
    confirmAction(`ロール「${role.name}」を削除しますか？`, () =>
      router.delete(`/roles/${role.id}`),
    )
  }

  return (
    <>
      <Head title="ロール権限" />
      <RolesIndexView
        permissions={permissions}
        roles={roles}
        pagination={pagination}
        form={form}
        error={errText(errors.base)}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
