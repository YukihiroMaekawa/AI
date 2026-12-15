import { Button, Group, Select, Stack, Text, Textarea, TextInput } from '@mantine/core'
import { Plus, Trash2 } from 'lucide-react'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type PaymentDestinationForm = {
  id?: number
  currency: string
  address: string
  _destroy?: boolean
}

export type SupplierFormData = {
  code: string
  name: string
  address: string
  payment_destinations_attributes: PaymentDestinationForm[]
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function SupplierFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  currencies,
  onFieldChange,
  onDestinationsChange,
  onSubmit,
}: {
  data: SupplierFormData
  errors: Record<string, string | string[] | undefined>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  currencies: string[]
  onFieldChange: (field: keyof SupplierFormData, value: string) => void
  onDestinationsChange: (destinations: PaymentDestinationForm[]) => void
  onSubmit: () => void
}) {
  const destinations = data.payment_destinations_attributes

  const updateDestination = (index: number, patch: Partial<PaymentDestinationForm>) => {
    onDestinationsChange(
      destinations.map((destination, i) =>
        i === index ? { ...destination, ...patch } : destination,
      ),
    )
  }

  const removeDestination = (index: number) => {
    const destination = destinations[index]
    if (destination.id) {
      updateDestination(index, { _destroy: true })
    } else {
      onDestinationsChange(destinations.filter((_, i) => i !== index))
    }
  }

  return (
    <FormPaper onSubmit={onSubmit} maw={720}>
      <Stack>
        <TextInput
          label="仕入先コード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => onFieldChange('code', e.target.value)}
          error={errText(errors.code)}
        />
        <TextInput
          label="名称"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <Textarea
          label="住所"
          rows={2}
          value={data.address}
          onChange={(e) => onFieldChange('address', e.target.value)}
          error={errText(errors.address)}
        />
        <Stack gap="xs">
          <Text fw={500} size="sm">
            支払い先
          </Text>
          <Text size="xs" c="dimmed">
            通貨とアドレスを登録します。支払いテストの送金先になります
          </Text>
          {destinations.map((destination, index) =>
            destination._destroy ? null : (
              <Group key={destination.id ?? `new-${index}`} align="flex-start" wrap="nowrap">
                <Select
                  label="通貨"
                  data={currencies}
                  value={destination.currency}
                  onChange={(value) =>
                    updateDestination(index, { currency: value ?? currencies[0] })
                  }
                  w={110}
                />
                <TextInput
                  label="アドレス"
                  value={destination.address}
                  onChange={(e) => updateDestination(index, { address: e.target.value })}
                  style={{ flex: 1 }}
                />
                <Button
                  variant="subtle"
                  color="red"
                  mt={26}
                  leftSection={<Trash2 size={14} />}
                  onClick={() => removeDestination(index)}
                >
                  削除
                </Button>
              </Group>
            ),
          )}
          {errText(errors['payment_destinations.address']) && (
            <Text size="xs" c="red">
              {errText(errors['payment_destinations.address'])}
            </Text>
          )}
          {errText(errors['payment_destinations.currency']) && (
            <Text size="xs" c="red">
              {errText(errors['payment_destinations.currency'])}
            </Text>
          )}
          <Group>
            <Button
              variant="light"
              leftSection={<Plus size={14} />}
              onClick={() =>
                onDestinationsChange([...destinations, { currency: currencies[0], address: '' }])
              }
            >
              支払い先を追加
            </Button>
          </Group>
        </Stack>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/suppliers" />
      </Stack>
    </FormPaper>
  )
}
