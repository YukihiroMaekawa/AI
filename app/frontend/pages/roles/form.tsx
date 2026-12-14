import { router, useForm } from '@inertiajs/react'
import RoleFormView, { RoleFormData, ScreenGroup } from './formView'

export type { RoleFormData, ScreenGroup } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当する
export default function RoleForm({
  initial,
  url,
  method,
  submitLabel,
  screenGroups,
  editable,
}: {
  initial: RoleFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  screenGroups: ScreenGroup[]
  editable: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<RoleFormData>(initial)

  const submit = () => {
    if (!editable) {
      router.get('/roles')
      return
    }
    if (method === 'post') post(url)
    else patch(url)
  }

  const toggleScreen = (key: string, checked: boolean) => {
    setData(
      'screen_keys',
      checked ? [...data.screen_keys, key] : data.screen_keys.filter((k) => k !== key),
    )
  }

  return (
    <RoleFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      screenGroups={screenGroups}
      editable={editable}
      onNameChange={(name) => setData('name', name)}
      onScreenToggle={toggleScreen}
      onSubmit={submit}
    />
  )
}
