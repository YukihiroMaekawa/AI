import { Head, Link } from '@inertiajs/react'
import { Button, Group, Paper, Stack, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'

type TicketIssuance = {
  ticket_type: string
  issuance_method_label: string
  seat_label: string | null
  ticket_code: string
  qr_code_svg: string | null
}

export default function TicketIssuances({
  order_number,
  ticket_issuances,
}: {
  order_number: string
  ticket_issuances: TicketIssuance[]
}) {
  return (
    <div>
      <Head title={`発券情報 ${order_number}`} />
      <Group justify="space-between" mb="lg">
        <PageTitle>発券情報: {order_number}</PageTitle>
        <Button component={Link} href="/orders" variant="default">
          注文一覧へ戻る
        </Button>
      </Group>
      <Stack>
        {ticket_issuances.map((issuance) => (
          <Paper key={issuance.ticket_code} withBorder radius="md" p="md">
            <Group align="flex-start">
              <Stack gap="xs">
                <Text fw={600}>{issuance.ticket_type}</Text>
                <Text size="sm">{issuance.issuance_method_label}</Text>
                {issuance.seat_label && <Text size="sm">座席: {issuance.seat_label}</Text>}
                <Text size="sm">発券コード: {issuance.ticket_code}</Text>
                {issuance.qr_code_svg && (
                  <img
                    src={`data:image/svg+xml;base64,${issuance.qr_code_svg}`}
                    alt={`${issuance.ticket_type}のQRコード`}
                    width={192}
                    height={192}
                  />
                )}
              </Stack>
            </Group>
          </Paper>
        ))}
        {ticket_issuances.length === 0 && (
          <Text c="dimmed">この注文にデジタルチケットはありません。</Text>
        )}
      </Stack>
    </div>
  )
}
