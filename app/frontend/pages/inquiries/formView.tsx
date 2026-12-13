import { NativeSelect, Stack, TextInput, Textarea } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import type { ValueOption } from '../../types'

export type InquiryFormData = {
  subject: string
  customer_name: string
  customer_contact: string
  category: string
  related_order_number: string
  body: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する。
// 本文（最初の発言）は登録時のみ入力する
export default function InquiryFormView({
  data,
  errors,
  processing,
  categories,
  showBody,
  submitLabel,
  backHref,
  onFieldChange,
  onSubmit,
}: {
  data: InquiryFormData
  errors: Record<string, string | string[]>
  processing: boolean
  categories: ValueOption[]
  showBody: boolean
  submitLabel: string
  backHref: string
  onFieldChange: (field: keyof InquiryFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={640}>
      <Stack gap="md">
        <TextInput
          label="件名"
          value={data.subject}
          onChange={(e) => onFieldChange('subject', e.target.value)}
          error={errText(errors.subject)}
        />
        <TextInput
          label="問い合わせ元氏名"
          value={data.customer_name}
          onChange={(e) => onFieldChange('customer_name', e.target.value)}
          error={errText(errors.customer_name)}
        />
        <TextInput
          label="連絡先"
          placeholder="電話番号・メールアドレスなど"
          value={data.customer_contact}
          onChange={(e) => onFieldChange('customer_contact', e.target.value)}
          error={errText(errors.customer_contact)}
        />
        <NativeSelect
          label="分類"
          value={data.category}
          onChange={(e) => onFieldChange('category', e.target.value)}
          data={categories}
          error={errText(errors.category)}
        />
        <TextInput
          label="関連注文番号"
          placeholder="任意。注文番号を入力すると紐付きます"
          value={data.related_order_number}
          onChange={(e) => onFieldChange('related_order_number', e.target.value)}
          error={errText(errors.related_order_number)}
        />
        {showBody && (
          <Textarea
            label="問い合わせ内容"
            autosize
            minRows={4}
            value={data.body}
            onChange={(e) => onFieldChange('body', e.target.value)}
            error={errText(errors.body ?? errors['inquiry_messages.body'])}
          />
        )}
        <FormActions submitLabel={submitLabel} processing={processing} backHref={backHref} />
      </Stack>
    </FormPaper>
  )
}
