import { Head, router, usePage } from '@inertiajs/react'
import UsersIndexView, { UserFilters, UserRow } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { errText } from '../../lib/format'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信を担当し、描画は View に委ねる
export default function UsersIndex({
  users,
  pagination,
  filters,
}: {
  users: UserRow[]
  pagination: Pagination
  filters: UserFilters
}) {
  const { form, setForm, search, movePage } = useListSearch('/users', filters)
  const { errors } = usePage().props as { errors?: Record<string, string | string[]> }

  const reissueConfirmation = (user: UserRow) => {
    confirmAction(
      `ユーザー「${user.name}（${user.email}）」へ認証リンクを再送しますか？古いリンクは無効になります。`,
      () => router.post(`/users/${user.id}/reissue_confirmation`),
    )
  }

  const destroy = (user: UserRow) => {
    confirmAction(`ユーザー「${user.name}（${user.email}）」を削除しますか？`, () =>
      router.delete(`/users/${user.id}`),
    )
  }

  return (
    <>
      <Head title="ユーザー管理" />
      <UsersIndexView
        users={users}
        pagination={pagination}
        form={form}
        error={errText(errors?.base)}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onReissueConfirmation={reissueConfirmation}
        onPageChange={movePage}
      />
    </>
  )
}
