import {
  Button,
  Group,
  NativeSelect,
  Select,
  Stack,
  Text,
  Textarea,
  TextInput,
} from '@mantine/core'
import { useEffect, useState } from 'react'
import type { ValueOption } from '../../types'
import { Plus, Trash2 } from 'lucide-react'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

function NetworkDisplay({ address }: { address: string }) {
  const [lookup, setLookup] = useState<{ address: string; network: string | null } | null>(null)

  useEffect(() => {
    if (!address.trim()) return

    const controller = new AbortController()
    const timeout = window.setTimeout(async () => {
      try {
        const response = await fetch(`/suppliers/network?address=${encodeURIComponent(address)}`, {
          signal: controller.signal,
        })
        if (!response.ok) {
          setLookup({ address, network: null })
          return
        }
        const result: { network: string | null } = await response.json()
        setLookup({ address, network: result.network })
      } catch {
        if (!controller.signal.aborted) setLookup({ address, network: null })
      }
    }, 250)

    return () => {
      window.clearTimeout(timeout)
      controller.abort()
    }
  }, [address])

  if (!address.trim()) return null

  const network = lookup?.address === address ? lookup.network : undefined

  return (
    <Text size="xs" c="dimmed">
      ネットワーク: {network === undefined ? '判定中…' : (network ?? '判定できません')}
    </Text>
  )
}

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
  closing_day: string
  payment_destinations_attributes: PaymentDestinationForm[]
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない。
// 支払い先のネスト状態操作はコンテナ側（useNestedItems）が持つ。
export default function SupplierFormView({
  data,
  closingDayOptions,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onDestinationChange,
  onAddDestination,
  onRemoveDestination,
  onSubmit,
}: {
  data: SupplierFormData
  closingDayOptions: ValueOption[]
  errors: Record<string, string | string[] | undefined>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof SupplierFormData, value: string) => void
  onDestinationChange: (index: number, patch: Partial<PaymentDestinationForm>) => void
  onAddDestination: () => void
  onRemoveDestination: (index: number) => void
  onSubmit: () => void
}) {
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
        <NativeSelect
          label="締め日"
          description="請求管理（支払い通知）の締めに使います"
          value={data.closing_day}
          onChange={(e) => onFieldChange('closing_day', e.target.value)}
          data={closingDayOptions}
          error={errText(errors.closing_day)}
        />
        <Stack gap="xs">
          <Text fw={500} size="sm">
            支払い先
          </Text>
          <Text size="xs" c="dimmed">
            通貨とアドレスを登録します。支払いテストの送金先になります
          </Text>
          {data.payment_destinations_attributes.map((destination, index) =>
            destination._destroy ? null : (
              <Group key={destination.id ?? `new-${index}`} align="flex-start" wrap="nowrap">
                <Select
                  label="通貨"
                  data={['USDT', 'USDC']}
                  value={destination.currency}
                  onChange={(value) => onDestinationChange(index, { currency: value ?? 'USDT' })}
                  w={110}
                />
                <Stack gap={2} style={{ flex: 1 }}>
                  <TextInput
                    label="アドレス"
                    value={destination.address}
                    onChange={(e) => onDestinationChange(index, { address: e.target.value })}
                  />
                  <NetworkDisplay address={destination.address} />
                </Stack>
                <Button
                  variant="subtle"
                  color="red"
                  mt={26}
                  leftSection={<Trash2 size={14} />}
                  onClick={() => onRemoveDestination(index)}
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
            <Button variant="light" leftSection={<Plus size={14} />} onClick={onAddDestination}>
              支払い先を追加
            </Button>
          </Group>
        </Stack>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/suppliers" />
      </Stack>
    </FormPaper>
  )
}
