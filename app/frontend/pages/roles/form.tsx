import { router } from '@inertiajs/react'
import { useMasterForm } from '../../lib/useMasterForm'
import RoleFormView, { Operation, RoleFormData, ScreenGroup } from './formView'

export type { Operation, RoleFormData, ScreenGroup } from './formView'

// コンテナコンポーネント: useMasterForm による状態と送信を担当する
export default function RoleForm({
  initial,
  url,
  method,
  submitLabel,
  screenGroups,
  operations,
  editable,
}: {
  initial: RoleFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  screenGroups: ScreenGroup[]
  operations: Operation[]
  editable: boolean
}) {
  const {
    data,
    setData,
    errors,
    processing,
    submit: submitForm,
  } = useMasterForm(initial, url, method)

  const submit = () => {
    if (!editable) {
      router.get('/roles')
      return
    }
    submitForm()
  }

  // 参照が前提: 参照を外すと追加・編集・削除も外れる（サーバー側でも強制する）
  const toggleOperation = (screenKey: string, operationKey: string, checked: boolean) => {
    const current = data.permissions[screenKey] ?? []
    let next: string[]
    if (operationKey === 'read' && !checked) {
      next = []
    } else if (checked) {
      next = [...current, operationKey]
    } else {
      next = current.filter((key) => key !== operationKey)
    }
    setData('permissions', { ...data.permissions, [screenKey]: next })
  }

  return (
    <RoleFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      screenGroups={screenGroups}
      operations={operations}
      editable={editable}
      onNameChange={(name) => setData('name', name)}
      onOperationToggle={toggleOperation}
      onSubmit={submit}
    />
  )
}
