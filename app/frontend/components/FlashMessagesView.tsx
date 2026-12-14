import { Alert, Stack } from '@mantine/core'
import { CircleCheck, TriangleAlert } from 'lucide-react'
import type { FlashData } from '../types'

// サーバーが redirect の notice / alert で送った flash メッセージの表示。
// どの文言を出すかはサーバーが決め、ここは種類ごとの色とアイコンで描画するだけ
export default function FlashMessagesView({
  flash,
  onClose,
}: {
  flash: FlashData
  onClose: (key: keyof FlashData) => void
}) {
  if (!flash.notice && !flash.alert) return null

  return (
    <Stack gap="sm" mb="md">
      {flash.notice && (
        <Alert
          color="teal"
          variant="light"
          icon={<CircleCheck size={18} />}
          withCloseButton
          closeButtonLabel="通知を閉じる"
          onClose={() => onClose('notice')}
        >
          {flash.notice}
        </Alert>
      )}
      {flash.alert && (
        <Alert
          color="red"
          variant="light"
          icon={<TriangleAlert size={18} />}
          withCloseButton
          closeButtonLabel="通知を閉じる"
          onClose={() => onClose('alert')}
        >
          {flash.alert}
        </Alert>
      )}
    </Stack>
  )
}
