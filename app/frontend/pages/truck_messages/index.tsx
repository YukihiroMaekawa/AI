import { useEffect, useState } from 'react'
import { Head, router, useForm } from '@inertiajs/react'
import { Badge, Button, Group, Paper, Select, Stack, Text, Textarea } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { subscribeTruckMessages } from '../../lib/cable'
import { useScreenPermissions } from '../../lib/useScreenPermissions'

export type TruckMessage = {
  id: number
  sender_type: 'admin' | 'driver'
  sender_name: string
  message_kind: 'free_text' | 'template'
  content: string
  created_at: string
}

type Terminal = { id: number; label: string }
type Template = { id: number; content: string }

export default function TruckMessagesIndex({
  vehicle_terminals,
  vehicle_terminal_id,
  messages,
  templates,
  stopped,
}: {
  vehicle_terminals: Terminal[]
  vehicle_terminal_id: number | null
  messages: TruckMessage[]
  templates: Template[]
  stopped: boolean | null
}) {
  const permissions = useScreenPermissions('truck_messages')
  const [liveMessages, setLiveMessages] = useState(messages)
  const [templateId, setTemplateId] = useState<string | null>(null)
  const [terminalStopped, setTerminalStopped] = useState(stopped)
  const form = useForm({ content: '', template_id: '', vehicle_terminal_id: 0 })
  const terminalId = vehicle_terminal_id

  useEffect(() => setLiveMessages(messages), [messages])
  useEffect(() => setTerminalStopped(stopped), [stopped])

  useEffect(() => {
    if (!terminalId) return
    return subscribeTruckMessages(
      terminalId,
      (message) => {
        setLiveMessages((current) =>
          current.some((item) => item.id === message.id)
            ? current
            : [...current, message].sort((a, b) => a.created_at.localeCompare(b.created_at)),
        )
      },
      setTerminalStopped,
    )
  }, [terminalId])

  const send = () => {
    if (!terminalId) return
    form.transform(() => ({
      content: templateId ? '' : form.data.content,
      template_id: templateId ?? '',
      vehicle_terminal_id: terminalId,
    }))
    form.post('/truck_messages', {
      onSuccess: () => {
        form.reset()
        setTemplateId(null)
      },
    })
  }

  return (
    <div>
      <Head title="トラック端末メッセージ" />
      <PageTitle mb="lg">トラック端末メッセージ</PageTitle>
      {vehicle_terminals.length === 0 ? (
        <Text c="dimmed">車両端末が登録されていません</Text>
      ) : (
        <Stack>
          <Group align="end">
            <Select
              label="車両端末"
              data={vehicle_terminals.map((terminal) => ({
                value: String(terminal.id),
                label: terminal.label,
              }))}
              value={terminalId ? String(terminalId) : null}
              onChange={(value) =>
                value && router.get('/truck_messages', { vehicle_terminal_id: value })
              }
              w={360}
            />
            <Badge color={terminalStopped ? 'green' : 'orange'}>
              {terminalStopped ? '停止中' : '走行中または未接続'}
            </Badge>
          </Group>
          <Paper withBorder p="md" radius="md">
            <Stack>
              {liveMessages.map((message) => (
                <Paper key={message.id} withBorder p="sm" radius="sm">
                  <Group justify="space-between" mb={4}>
                    <Text fw={600}>{message.sender_name}</Text>
                    <Text size="xs" c="dimmed">
                      {new Date(message.created_at).toLocaleString()}
                    </Text>
                  </Group>
                  <Text style={{ whiteSpace: 'pre-wrap' }}>{message.content}</Text>
                </Paper>
              ))}
              {liveMessages.length === 0 && <Text c="dimmed">メッセージはありません</Text>}
            </Stack>
          </Paper>
          {permissions.create && terminalId && (
            <Paper withBorder p="md" radius="md">
              <Stack>
                <Select
                  label="管理者向け定型文"
                  placeholder="フリーテキストを入力"
                  clearable
                  data={templates.map((template) => ({
                    value: String(template.id),
                    label: template.content,
                  }))}
                  value={templateId}
                  onChange={setTemplateId}
                />
                {!templateId && (
                  <Textarea
                    label="メッセージ"
                    value={form.data.content}
                    onChange={(event) => form.setData('content', event.currentTarget.value)}
                    error={form.errors.content}
                    maxLength={1000}
                  />
                )}
                {Object.values(form.errors).filter(Boolean).join(', ') && (
                  <Text c="red">{Object.values(form.errors).filter(Boolean).join(', ')}</Text>
                )}
                <Group justify="end">
                  <Button
                    onClick={send}
                    loading={form.processing}
                    disabled={!templateId && !form.data.content.trim()}
                  >
                    送信
                  </Button>
                </Group>
              </Stack>
            </Paper>
          )}
        </Stack>
      )}
    </div>
  )
}
