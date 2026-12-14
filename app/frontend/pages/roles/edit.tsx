import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import RoleForm, { ScreenGroup } from './form'

export default function RolesEdit({
  role,
  screen_groups,
}: {
  role: { id: number; name: string; editable: boolean; screen_keys: string[] }
  screen_groups: ScreenGroup[]
}) {
  return (
    <div>
      <Head title="ロール編集" />
      <PageTitle mb="lg">ロール編集</PageTitle>
      <RoleForm
        initial={{ name: role.name, screen_keys: role.screen_keys }}
        url={`/roles/${role.id}`}
        method="patch"
        submitLabel="更新する"
        screenGroups={screen_groups}
        editable={role.editable}
      />
    </div>
  )
}
