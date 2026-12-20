import { useMasterForm } from '../../lib/useMasterForm'
import SalesUnitFormView from './formView'
import type { LabeledOption } from '../../types'

export type SalesUnitFormData = { code: string; name: string; tour_id: number | string }

export default function SalesUnitForm({
  initial,
  tours,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: SalesUnitFormData
  tours: LabeledOption[]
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
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
