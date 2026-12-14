import { Button, Card, Group, Stack, Text, Textarea, TextInput } from '@mantine/core'
import { Mail } from 'lucide-react'
import { errText } from '../../../lib/format'

// メールの件名・本文と送信ボタン
export default function MailContentSectionView({
  subject,
  body,
  errors,
  processing,
  selectedCount,
  onSubjectChange,
  onBodyChange,
  onSend,
}: {
  subject: string
  body: string
  errors: Record<string, string | string[]>
  processing: boolean
  selectedCount: number
  onSubjectChange: (value: string) => void
  onBodyChange: (value: string) => void
  onSend: () => void
}) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Text fw={600} mb="sm">
        メール内容
      </Text>
      <Stack>
        <TextInput
          label="件名"
          value={subject}
          error={errText(errors.subject)}
          onChange={(e) => onSubjectChange(e.target.value)}
        />
        <Textarea
          label="本文"
          autosize
          minRows={6}
          value={body}
          error={errText(errors.body)}
          onChange={(e) => onBodyChange(e.target.value)}
        />
        {errText(errors.customer_mail_deliveries) && (
          <Text c="red" size="sm">
            {errText(errors.customer_mail_deliveries)}
          </Text>
        )}
        <Group justify="flex-end">
          <Button
            leftSection={<Mail size={16} />}
            disabled={selectedCount === 0 || processing}
            onClick={onSend}
          >
            選択した{selectedCount}件へ送信する
          </Button>
        </Group>
      </Stack>
    </Card>
  )
}
