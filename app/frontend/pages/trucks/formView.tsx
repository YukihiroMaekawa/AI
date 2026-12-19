import { useState } from 'react'
import {
  Box,
  FileInput,
  Image,
  NativeSelect,
  NumberInput,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { ImageOff } from 'lucide-react'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../types'

export type TruckFormData = {
  id?: number
  vehicle_number: string
  registration_number: string
  vehicle_type: string
  capacity: number | string
  warehouse_id: number | string
  status: string
  inspection_due_on: string
  photo: File | null
  photo_url?: string | null
}

export default function TruckFormView({
  data,
  errors,
  processing,
  warehouses,
  statuses,
  photoAccept,
  submitLabel,
  vehicleNumberReadOnly,
  photoPreviewUrl,
  onFieldChange,
  onSubmit,
}: {
  data: TruckFormData
  errors: Partial<Record<keyof TruckFormData, string | string[]>>
  processing: boolean
  warehouses: LabeledOption[]
  statuses: ValueOption[]
  photoAccept: string
  submitLabel: string
  vehicleNumberReadOnly?: boolean
  photoPreviewUrl: string | null
  onFieldChange: (field: keyof TruckFormData, value: string | number | File | null) => void
  onSubmit: () => void
}) {
  const [previewError, setPreviewError] = useState(false)
  const preview = photoPreviewUrl || data.photo_url

  return (
    <FormPaper onSubmit={onSubmit} maw={680}>
      <Stack>
        <TextInput
          label="車両番号"
          value={data.vehicle_number}
          readOnly={vehicleNumberReadOnly}
          onChange={(event) => onFieldChange('vehicle_number', event.currentTarget.value)}
          error={errText(errors.vehicle_number)}
        />
        <TextInput
          label="ナンバー"
          value={data.registration_number}
          onChange={(event) => onFieldChange('registration_number', event.currentTarget.value)}
          error={errText(errors.registration_number)}
        />
        <TextInput
          label="車種"
          value={data.vehicle_type}
          onChange={(event) => onFieldChange('vehicle_type', event.currentTarget.value)}
          error={errText(errors.vehicle_type)}
        />
        <NumberInput
          label="積載量"
          description="梱包サイズ区分と同じ単位で入力してください"
          min={0}
          decimalScale={2}
          value={data.capacity}
          onChange={(value) => onFieldChange('capacity', String(value))}
          error={errText(errors.capacity)}
        />
        <NativeSelect
          label="所属倉庫"
          value={data.warehouse_id}
          onChange={(event) => onFieldChange('warehouse_id', event.currentTarget.value)}
          data={selectOptions(warehouses, '選択してください')}
          error={errText(errors.warehouse_id)}
        />
        <NativeSelect
          label="状態"
          value={data.status}
          onChange={(event) => onFieldChange('status', event.currentTarget.value)}
          data={statuses.map(({ value, label }) => ({ value, label }))}
          error={errText(errors.status)}
        />
        <TextInput
          label="車検期限"
          type="date"
          value={data.inspection_due_on}
          onChange={(event) => onFieldChange('inspection_due_on', event.currentTarget.value)}
          error={errText(errors.inspection_due_on)}
        />
        <Stack gap="xs">
          <Text size="sm" fw={500}>
            トラック写真
          </Text>
          {preview && !previewError ? (
            <Image
              src={preview}
              alt="トラック写真"
              maw={320}
              mah={220}
              fit="contain"
              radius="md"
              onError={() => setPreviewError(true)}
            />
          ) : (
            <Box c="dimmed">
              <ImageOff size={24} />
            </Box>
          )}
          <FileInput
            label="写真をアップロード"
            description="PNG / JPEG / GIF / WebP、5MBまで"
            accept={photoAccept}
            value={data.photo}
            onChange={(file) => {
              setPreviewError(false)
              onFieldChange('photo', file)
            }}
            error={errText(errors.photo)}
            clearable
          />
        </Stack>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/trucks" />
      </Stack>
    </FormPaper>
  )
}
