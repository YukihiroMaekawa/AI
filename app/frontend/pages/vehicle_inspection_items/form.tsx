import { useMasterForm } from '../../lib/useMasterForm'
import { NumberInput, Stack, Switch, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type VehicleInspectionItemFormData = {
  id?: number
  name: string
  position: number
  active: boolean
}

export default function VehicleInspectionItemForm({
  initial,
  url,
  method,
  submitLabel,
}: {
  initial: VehicleInspectionItemFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)
  return (
    <FormPaper onSubmit={submit} maw={600}>
      <Stack>
        <TextInput
          label="点検項目"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
          maxLength={100}
          required
        />
        <NumberInput
          label="表示順"
          value={data.position}
          onChange={(value) => onFieldChange('position', Number(value) || 0)}
          min={0}
          error={errText(errors.position)}
        />
        <Switch
          label="有効"
          checked={data.active}
          onChange={(e) => onFieldChange('active', e.currentTarget.checked)}
          error={errText(errors.active)}
        />
        <FormActions
          submitLabel={submitLabel}
          processing={processing}
          backHref="/vehicle_inspection_items"
        />
      </Stack>
    </FormPaper>
  )
}
