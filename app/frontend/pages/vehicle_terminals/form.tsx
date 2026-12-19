import { useMasterForm } from '../../lib/useMasterForm'
import { NativeSelect, PasswordInput, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type VehicleTerminalFormData = { terminal_code: string; truck_id: string; password: string }

export default function VehicleTerminalForm({
  initial,
  trucks,
  url,
  method,
  submitLabel,
}: {
  initial: VehicleTerminalFormData
  trucks: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)
  return (
    <FormPaper onSubmit={submit} maw={600}>
      <Stack>
        <TextInput
          label="端末ID"
          value={data.terminal_code}
          readOnly={method === 'patch'}
          onChange={(e) => onFieldChange('terminal_code', e.target.value)}
          error={errText(errors.terminal_code)}
        />
        <NativeSelect
          label="紐付けるトラック"
          value={data.truck_id}
          data={selectOptions(trucks, '選択してください')}
          onChange={(e) => onFieldChange('truck_id', e.target.value)}
          error={errText(errors.truck_id)}
        />
        <PasswordInput
          label="6桁パスワード"
          description="編集時は変更するときだけ入力してください"
          value={data.password}
          inputMode="numeric"
          maxLength={6}
          onChange={(e) => onFieldChange('password', e.target.value)}
          error={errText(errors.password)}
        />
        <FormActions
          submitLabel={submitLabel}
          processing={processing}
          backHref="/vehicle_terminals"
        />
      </Stack>
    </FormPaper>
  )
}
