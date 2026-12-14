import { Stack, Textarea, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type SupplierFormData = {
  code: string
  name: string
  address: string
  usdt_payment_address: string
  ethereum_payment_address: string
  solana_payment_address: string
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function SupplierFormView({
  data,
  errors,
  processing,
  submitLabel,
  codeReadOnly,
  onFieldChange,
  onSubmit,
}: {
  data: SupplierFormData
  errors: Partial<Record<keyof SupplierFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  codeReadOnly?: boolean
  onFieldChange: (field: keyof SupplierFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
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
        <TextInput
          label="USDT支払いアドレス（TRON）"
          description="TRONアドレス（Tで始まる34文字）。支払いテストの送金先になります"
          value={data.usdt_payment_address}
          onChange={(e) => onFieldChange('usdt_payment_address', e.target.value)}
          error={errText(errors.usdt_payment_address)}
        />
        <TextInput
          label="Solana支払いアドレス"
          description="Solanaアドレス（Base58）。USDC支払いテストの送金先になります"
          value={data.solana_payment_address}
          onChange={(e) => onFieldChange('solana_payment_address', e.target.value)}
          error={errText(errors.solana_payment_address)}
        />
        <TextInput
          label="Ethereum支払いアドレス"
          description="Ethereumアドレス（0xで始まる42文字）。USDT/USDC支払いテストの送金先になります"
          value={data.ethereum_payment_address}
          onChange={(e) => onFieldChange('ethereum_payment_address', e.target.value)}
          error={errText(errors.ethereum_payment_address)}
        />
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/suppliers" />
      </Stack>
    </FormPaper>
  )
}
