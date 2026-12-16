import { Box, Checkbox, FileInput, Image, Stack, Text } from '@mantine/core'
import { ImageOff } from 'lucide-react'
import { errText } from '../../../lib/format'
import type { FormErrors, ProductVariantForm } from './types'

// プレゼンテーションコンポーネント: 商品特性ごとの画像プレビューと
// アップロード・削除チェックを描画する。プレビューURLはコンテナが作る。
export default function VariantImageFieldView({
  variant,
  previewUrl,
  errors,
  imageAccept,
  onVariantChange,
}: {
  variant: ProductVariantForm
  previewUrl: string | null
  errors: FormErrors
  imageAccept: string
  onVariantChange: (patch: Partial<ProductVariantForm>) => void
}) {
  return (
    <Stack gap="xs">
      <Text size="sm" fw={500}>
        商品画像
      </Text>
      {previewUrl ? (
        <Image src={previewUrl} alt="商品画像" maw={320} mah={320} fit="contain" radius="md" />
      ) : (
        <Box
          w={160}
          h={120}
          style={{
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 4,
            border: '1px dashed var(--mantine-color-gray-4)',
            borderRadius: 'var(--mantine-radius-md)',
            color: 'var(--mantine-color-dimmed)',
          }}
        >
          <ImageOff size={24} />
          <Text size="xs">画像なし</Text>
        </Box>
      )}
      <FileInput
        label="画像をアップロード"
        description="PNG / JPEG / GIF / WebP、5MBまで。特性ごとに1枚だけ登録できます"
        accept={imageAccept}
        value={variant.image}
        onChange={(file) => onVariantChange({ image: file })}
        error={errText(errors['product_variants.image'])}
        clearable
      />
      {variant.image_url && !variant.image && (
        <Checkbox
          label="画像を削除する"
          checked={variant.remove_image}
          onChange={(e) => onVariantChange({ remove_image: e.currentTarget.checked })}
        />
      )}
    </Stack>
  )
}
