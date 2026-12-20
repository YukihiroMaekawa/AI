import { useForm } from '@inertiajs/react'
import { NativeSelect, NumberInput, Stack, TextInput } from '@mantine/core'
import FormPaper from '../../components/FormPaper'
import FormActions from '../../components/FormActions'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type PerformanceFormData = {
  tour_id: string
  venue_id: string
  code: string
  starts_at: string
  ticket_capacity: string | number
}

export default function PerformanceForm({
  initial,
  tours,
  venues,
  url,
  method,
  submitLabel,
}: {
  initial: PerformanceFormData
  tours: LabeledOption[]
  venues: LabeledOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const form = useForm(initial)
  const errors = form.errors as unknown as Record<string, string | string[] | undefined>
  const submit = () => {
    if (method === 'post') form.post(url)
    else form.patch(url)
  }

  return (
    <FormPaper onSubmit={submit} maw={600}>
      <Stack>
        <NativeSelect
          label="ツアー"
          value={form.data.tour_id}
          onChange={(event) => form.setData('tour_id', event.target.value)}
          data={selectOptions(tours, '選択してください')}
          error={errText(errors.tour_id)}
        />
        <NativeSelect
          label="会場"
          value={form.data.venue_id}
          onChange={(event) => form.setData('venue_id', event.target.value)}
          data={selectOptions(venues, '選択してください')}
          error={errText(errors.venue_id)}
        />
        <TextInput
          label="公演コード"
          value={form.data.code}
          onChange={(event) => form.setData('code', event.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="公演日時"
          type="datetime-local"
          value={form.data.starts_at}
          onChange={(event) => form.setData('starts_at', event.target.value)}
          error={errText(errors.starts_at)}
        />
        <NumberInput
          label="チケット定員"
          min={1}
          value={form.data.ticket_capacity}
          onChange={(value) => form.setData('ticket_capacity', String(value))}
          error={errText(errors.ticket_capacity)}
        />
        {errors.base && <div role="alert">{errText(errors.base)}</div>}
        <FormActions
          submitLabel={submitLabel}
          processing={form.processing}
          backHref="/performances"
        />
      </Stack>
    </FormPaper>
  )
}
