import { useMasterForm } from '../../lib/useMasterForm'
import { Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type DriverFormData = { driver_code: string; name: string; phone: string }

export default function DriverForm({
  initial,
  url,
  method,
  submitLabel,
}: {
  initial: DriverFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)
  return (
    <FormPaper onSubmit={submit} maw={600}>
      <Stack>
        <TextInput
          label="ドライバーID"
          value={data.driver_code}
          readOnly={method === 'patch'}
          onChange={(e) => onFieldChange('driver_code', e.target.value)}
          error={errText(errors.driver_code)}
        />
        <TextInput
          label="氏名"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <TextInput
          label="電話番号"
          value={data.phone}
          onChange={(e) => onFieldChange('phone', e.target.value)}
          error={errText(errors.phone)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/drivers" />
      </Stack>
    </FormPaper>
  )
}
