import { useEffect, useMemo } from 'react'
import { useMasterForm } from '../../lib/useMasterForm'
import type { LabeledOption, ValueOption } from '../../types'
import TruckFormView, { TruckFormData } from './formView'

export type { TruckFormData } from './formView'

export default function TruckForm({
  initial,
  warehouses,
  statuses,
  photoAccept,
  url,
  method,
  submitLabel,
  vehicleNumberReadOnly,
}: {
  initial: TruckFormData
  warehouses: LabeledOption[]
  statuses: ValueOption[]
  photoAccept: string
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  vehicleNumberReadOnly?: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)
  const photoPreviewUrl = useMemo(
    () => (data.photo ? URL.createObjectURL(data.photo) : null),
    [data.photo],
  )

  useEffect(
    () => () => {
      if (photoPreviewUrl) URL.revokeObjectURL(photoPreviewUrl)
    },
    [photoPreviewUrl],
  )

  return (
    <TruckFormView
      data={data}
      errors={errors}
      processing={processing}
      warehouses={warehouses}
      statuses={statuses}
      photoAccept={photoAccept}
      submitLabel={submitLabel}
      vehicleNumberReadOnly={vehicleNumberReadOnly}
      photoPreviewUrl={photoPreviewUrl}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
