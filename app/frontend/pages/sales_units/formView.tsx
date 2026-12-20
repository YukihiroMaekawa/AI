import { NativeSelect, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'
import type { SalesUnitFormData } from './form'

export default function SalesUnitFormView({
  data,
  errors,
  processing,
  tours,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: SalesUnitFormData
  errors: Partial<Record<keyof SalesUnitFormData, string | string[]>>
  processing: boolean
  tours: LabeledOption[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof SalesUnitFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <NativeSelect
          label="ツアー"
          value={String(data.tour_id)}
          onChange={(event) => onFieldChange('tour_id', event.target.value)}
          data={selectOptions(tours, '選択してください')}
          error={errText(errors.tour_id)}
        />
        <TextInput
          label="販売単位コード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(event) => onFieldChange('code', event.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="名称"
          value={data.name}
          onChange={(event) => onFieldChange('name', event.target.value)}
          error={errText(errors.name)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/sales_units" />
      </Stack>
    </FormPaper>
  )
}
