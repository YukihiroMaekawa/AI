import { useMasterForm } from '../../lib/useMasterForm'
import SalesUnitFormView from './formView'
import type { LabeledOption } from '../../types'

export type SalesUnitFormData = {
  code: string
  name: string
  tour_id: number | string
  sale_method: string
  application_starts_at: string
  application_ends_at: string
  draw_at: string
  payment_deadline_at: string
  price: number | string
  target_audience: string
  seat_type_selection_enabled: boolean
}

export default function SalesUnitForm({
  initial,
  tours,
  saleMethods,
  seatTypeSelectionOptions,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: SalesUnitFormData
  tours: LabeledOption[]
  saleMethods: { value: string; label: string }[]
  seatTypeSelectionOptions: { value: boolean; label: string }[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <SalesUnitFormView
      data={data}
      errors={errors}
      processing={processing}
      tours={tours}
      saleMethods={saleMethods}
      seatTypeSelectionOptions={seatTypeSelectionOptions}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
