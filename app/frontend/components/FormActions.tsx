import { Link } from '@inertiajs/react'
import { Button, Group } from '@mantine/core'

// マスターフォーム末尾の送信／一覧に戻るボタン群
export default function FormActions({
  submitLabel,
  processing,
  backHref,
}: {
  submitLabel: string
  processing: boolean
  backHref: string
}) {
  return (
    <Group mt="xs">
      <Button type="submit" loading={processing}>
        {submitLabel}
      </Button>
      <Button component={Link} href={backHref} variant="subtle" color="gray">
        一覧に戻る
      </Button>
    </Group>
  )
}
