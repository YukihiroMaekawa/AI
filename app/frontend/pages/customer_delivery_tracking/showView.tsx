import { Alert, Badge, Button, Group, Paper, Stack, Text, TextInput, Title } from '@mantine/core'
import type { FormEvent } from 'react'

export type DeliveryTracking = {
  found: boolean
  order_number?: string
  arrival_window?: string | null
  delivery_status?: string
  locations?: { latitude: number; longitude: number; recorded_at: string }[]
}

function LocationMap({ locations }: { locations: NonNullable<DeliveryTracking['locations']> }) {
  if (locations.length === 0) {
    return (
      <Alert color="gray" title="現在位置を取得できません">
        現在地が未登録、または位置情報基盤を利用できません。配送状況は引き続き確認できます。
      </Alert>
    )
  }

  const latitudes = locations.map((location) => location.latitude)
  const longitudes = locations.map((location) => location.longitude)
  const latitudePadding = Math.max((Math.max(...latitudes) - Math.min(...latitudes)) * 0.15, 0.01)
  const longitudePadding = Math.max(
    (Math.max(...longitudes) - Math.min(...longitudes)) * 0.15,
    0.01,
  )
  const minLatitude = Math.min(...latitudes) - latitudePadding
  const maxLatitude = Math.max(...latitudes) + latitudePadding
  const minLongitude = Math.min(...longitudes) - longitudePadding
  const maxLongitude = Math.max(...longitudes) + longitudePadding

  return (
    <Paper withBorder p="md" radius="md">
      <Stack gap="xs">
        <svg
          aria-label="ドライバーの現在位置を示す緯度経度マップ"
          role="img"
          viewBox="0 0 1000 480"
          style={{ width: '100%', height: 320, background: 'var(--mantine-color-gray-0)' }}
        >
          {[0, 1, 2, 3, 4].map((line) => (
            <g key={line} stroke="var(--mantine-color-gray-3)" strokeWidth="1">
              <line x1={70 + line * 215} y1="30" x2={70 + line * 215} y2="450" />
              <line x1="70" y1={30 + line * 105} x2="930" y2={30 + line * 105} />
            </g>
          ))}
          {locations.map((location) => {
            const x =
              70 + ((location.longitude - minLongitude) / (maxLongitude - minLongitude)) * 860
            const y = 30 + ((maxLatitude - location.latitude) / (maxLatitude - minLatitude)) * 420
            return (
              <g key={`${location.recorded_at}-${location.latitude}-${location.longitude}`}>
                <circle
                  cx={x}
                  cy={y}
                  r="12"
                  fill="var(--mantine-color-blue-7)"
                  stroke="white"
                  strokeWidth="3"
                />
                <text x={x + 16} y={y + 5} fontSize="16" fontWeight="600">
                  現在位置
                </text>
              </g>
            )
          })}
        </svg>
        <Group justify="space-between">
          <Text size="xs" c="dimmed">
            緯度 {minLatitude.toFixed(4)}° 〜 {maxLatitude.toFixed(4)}°
          </Text>
          <Text size="xs" c="dimmed">
            経度 {minLongitude.toFixed(4)}° 〜 {maxLongitude.toFixed(4)}°
          </Text>
        </Group>
        {locations.map((location) => (
          <Text
            key={`${location.recorded_at}-${location.latitude}-${location.longitude}`}
            size="xs"
            c="dimmed"
          >
            緯度 {location.latitude}° / 経度 {location.longitude}° ・最終更新 {location.recorded_at}
          </Text>
        ))}
      </Stack>
    </Paper>
  )
}

export default function CustomerDeliveryTrackingShowView({
  orderNumber,
  searchPerformed,
  tracking,
  onOrderNumberChange,
  onSearch,
}: {
  orderNumber: string
  searchPerformed: boolean
  tracking: DeliveryTracking | null
  onOrderNumberChange: (value: string) => void
  onSearch: (event: FormEvent<HTMLFormElement>) => void
}) {
  return (
    <Stack maw={640} mx="auto" gap="lg">
      <div>
        <Title order={2}>顧客向け配送状況</Title>
        <Text c="dimmed" mt="xs">
          注文番号を入力して配送状況をご確認ください。
        </Text>
      </div>

      <Paper component="form" withBorder p="lg" radius="md" onSubmit={onSearch}>
        <Stack>
          <TextInput
            label="注文番号"
            value={orderNumber}
            onChange={(event) => onOrderNumberChange(event.currentTarget.value)}
            required
          />
          <Button type="submit">配送状況を検索</Button>
        </Stack>
      </Paper>

      {searchPerformed && tracking && !tracking.found && (
        <Alert color="yellow" role="status">
          該当する注文番号が見つかりませんでした。
        </Alert>
      )}

      {tracking?.found && (
        <Paper withBorder p="lg" radius="md">
          <Stack>
            <Title order={3}>注文 {tracking.order_number}</Title>
            <div>
              <Text size="sm" c="dimmed">
                配送状態
              </Text>
              <Badge size="lg" mt="xs">
                {tracking.delivery_status}
              </Badge>
            </div>
            <div>
              <Text size="sm" c="dimmed">
                到着予定時間帯
              </Text>
              <Text fw={600}>{tracking.arrival_window || '未設定'}</Text>
            </div>
            <LocationMap locations={tracking.locations ?? []} />
          </Stack>
        </Paper>
      )}
    </Stack>
  )
}
