import { NativeSelect, NumberInput, Stack, TextInput } from '@mantine/core'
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
  saleMethods,
  seatTypeSelectionOptions,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: SalesUnitFormData
  errors: Partial<Record<keyof SalesUnitFormData, string | string[]>>
  processing: boolean
  tours: LabeledOption[]
  saleMethods: { value: string; label: string }[]
  seatTypeSelectionOptions: { value: boolean; label: string }[]
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof SalesUnitFormData, value: string | boolean) => void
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
        <NativeSelect
          label="販売方法"
          value={data.sale_method}
          onChange={(event) => onFieldChange('sale_method', event.target.value)}
          data={saleMethods}
          error={errText(errors.sale_method)}
        />
        <NativeSelect
          label="申込時の席種指定"
          value={String(data.seat_type_selection_enabled)}
          onChange={(event) =>
            onFieldChange('seat_type_selection_enabled', event.target.value === 'true')
          }
          data={seatTypeSelectionOptions.map((option) => ({
            value: String(option.value),
            label: option.label,
          }))}
          error={errText(errors.seat_type_selection_enabled)}
        />
        <TextInput
          label="申込開始日時"
          type="datetime-local"
          value={data.application_starts_at}
          onChange={(event) => onFieldChange('application_starts_at', event.target.value)}
          error={errText(errors.application_starts_at)}
        />
        <TextInput
          label="申込締切日時"
          type="datetime-local"
          value={data.application_ends_at}
          onChange={(event) => onFieldChange('application_ends_at', event.target.value)}
          error={errText(errors.application_ends_at)}
        />
        <TextInput
          label="抽選日時"
          type="datetime-local"
          value={data.draw_at}
          onChange={(event) => onFieldChange('draw_at', event.target.value)}
          error={errText(errors.draw_at)}
        />
        <TextInput
          label="入金期限"
          type="datetime-local"
          value={data.payment_deadline_at}
          onChange={(event) => onFieldChange('payment_deadline_at', event.target.value)}
          error={errText(errors.payment_deadline_at)}
        />
        <NumberInput
          label="チケット価格（円）"
          min={1}
          value={data.price}
          onChange={(value) => onFieldChange('price', String(value))}
          error={errText(errors.price)}
        />
        <TextInput
          label="対象者"
          value={data.target_audience}
          onChange={(event) => onFieldChange('target_audience', event.target.value)}
          error={errText(errors.target_audience)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/sales_units" />
      </Stack>
    </FormPaper>
  )
}
