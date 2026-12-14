import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import UserForm from './form'
import type { LabeledOption } from '../../types'

export default function UsersEdit({
  user,
  roles,
}: {
  user: {
    id: number
    email: string
    name: string
    role_id: number
    active: boolean
    password_changeable: boolean
  }
  roles: LabeledOption[]
}) {
  return (
    <div>
      <Head title="ユーザー編集" />
      <PageTitle mb="lg">ユーザー編集</PageTitle>
      <UserForm
        initial={{
          email: user.email,
          name: user.name,
          role_id: user.role_id,
          active: user.active,
          password: '',
          password_confirmation: '',
        }}
        url={`/users/${user.id}`}
        method="patch"
        submitLabel="更新する"
        roles={roles}
        showPassword={user.password_changeable}
      />
    </div>
  )
}
