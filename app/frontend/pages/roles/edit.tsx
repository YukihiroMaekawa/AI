import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import RoleForm, { Operation, ScreenGroup } from './form'

export default function RolesEdit({
  role,
  screen_groups,
  operations,
}: {
  role: { id: number; name: string; editable: boolean; permissions: Record<string, string[]> }
  screen_groups: ScreenGroup[]
  operations: Operation[]
}) {
  return (
    <div>
      <Head title="ロール編集" />
      <PageTitle mb="lg">ロール編集</PageTitle>
      <RoleForm
        initial={{ name: role.name, permissions: role.permissions }}
        url={`/roles/${role.id}`}
        method="patch"
        submitLabel="更新する"
        screenGroups={screen_groups}
        operations={operations}
        editable={role.editable}
      />
    </div>
  )
}
