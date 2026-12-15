import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import RoleForm, { Operation, RoleFormData, ScreenGroup } from './form'

export default function RolesNew({
  role,
  screen_groups,
  operations,
}: {
  role: RoleFormData
  screen_groups: ScreenGroup[]
  operations: Operation[]
}) {
  return (
    <div>
      <Head title="ロール登録" />
      <PageTitle mb="lg">ロール登録</PageTitle>
      <RoleForm
        initial={role}
        url="/roles"
        method="post"
        submitLabel="登録する"
        screenGroups={screen_groups}
        operations={operations}
        editable
      />
    </div>
  )
}
