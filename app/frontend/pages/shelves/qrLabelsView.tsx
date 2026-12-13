import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Button, Group, Paper, SimpleGrid, Stack, Text } from '@mantine/core'
import { Printer } from 'lucide-react'

export type ShelfQrLabel = {
  id: number
  warehouse_label: string
  location_label: string
  code: string
  name: string
  qr_payload: string
  qr_svg: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function ShelfQrLabelsView({
  shelves,
  onPrint,
}: {
  shelves: ShelfQrLabel[]
  onPrint: () => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>棚QRラベル</PageTitle>
        <Group gap="xs">
          <Button component={Link} href="/shelves" variant="subtle" color="gray">
            棚マスターに戻る
          </Button>
          <Button onClick={onPrint} leftSection={<Printer size={16} />}>
            印刷する
          </Button>
        </Group>
      </Group>
      <Text c="dimmed" mb="lg">
        検品で読み取る棚QRの一覧です。印刷して各棚に貼ってください。
      </Text>
      {shelves.length === 0 ? (
        <Text c="dimmed">棚が登録されていません</Text>
      ) : (
        <SimpleGrid cols={{ base: 1, sm: 2, md: 3 }} spacing="md">
          {shelves.map((shelf) => (
            <Paper key={shelf.id} withBorder radius="md" p="md">
              <Stack align="center" gap="xs">
                <div dangerouslySetInnerHTML={{ __html: shelf.qr_svg }} />
                <Text fw={700}>
                  {shelf.location_label} / 棚{shelf.code}
                  {shelf.name ? `（${shelf.name}）` : ''}
                </Text>
                <Text size="sm" c="dimmed">
                  {shelf.warehouse_label}
                </Text>
                <Text size="xs" c="dimmed" style={{ wordBreak: 'break-all' }}>
                  {shelf.qr_payload}
                </Text>
              </Stack>
            </Paper>
          ))}
        </SimpleGrid>
      )}
    </div>
  )
}
