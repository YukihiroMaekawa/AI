import { useMasterForm } from '../../lib/useMasterForm'
import { NativeSelect, NumberInput, Stack, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type SeatFormData = {
  venue_id: number | string
  seat_type: string
  row_number: number | string
  seat_number: number | string
}

export default function SeatForm({
  initial,
  venues,
  url,
  method,
  submitLabel,
}: {
  initial: SeatFormData
  venues: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <FormPaper onSubmit={submit} maw={600}>
      <Stack>
        <NativeSelect
          label="会場"
          value={String(data.venue_id)}
          onChange={(event) => onFieldChange('venue_id', event.target.value)}
          data={selectOptions(venues, '選択してください')}
          error={errText(errors.venue_id)}
        />
        <TextInput
          label="座席種別"
          value={data.seat_type}
          onChange={(event) => onFieldChange('seat_type', event.target.value)}
          error={errText(errors.seat_type)}
        />
        <NumberInput
          label="列"
          min={1}
          value={data.row_number}
          onChange={(value) => onFieldChange('row_number', String(value))}
          error={errText(errors.row_number)}
        />
        <NumberInput
          label="番号"
          min={1}
          value={data.seat_number}
          onChange={(value) => onFieldChange('seat_number', String(value))}
          error={errText(errors.seat_number)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/seats" />
      </Stack>
    </FormPaper>
  )
}
