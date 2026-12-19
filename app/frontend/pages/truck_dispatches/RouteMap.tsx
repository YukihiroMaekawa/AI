import { Text } from '@mantine/core'

type RouteStop = {
  id: number
  visit_order: number | null
  locality: string
}

export default function RouteMap({
  truckLabel,
  stops,
}: {
  truckLabel: string
  stops: RouteStop[]
}) {
  const orderedStops = stops
    .filter((stop) => stop.visit_order !== null)
    .sort((left, right) => left.visit_order! - right.visit_order!)
  const width = Math.max(260, orderedStops.length * 120)
  const points = orderedStops.map((stop, index) => ({
    stop,
    x: 40 + index * 110,
    y: index % 2 === 0 ? 48 : 104,
  }))

  if (points.length === 0) {
    return (
      <Text c="dimmed" size="sm">
        訪問先はありません。
      </Text>
    )
  }

  return (
    <svg
      role="img"
      aria-label={`${truckLabel}の訪問順模式図`}
      viewBox={`0 0 ${width} 145`}
      width="100%"
      style={{ maxWidth: width, minWidth: 260 }}
    >
      {points.length > 1 && (
        <polyline
          points={points.map(({ x, y }) => `${x},${y}`).join(' ')}
          fill="none"
          stroke="var(--mantine-color-blue-6)"
          strokeWidth="3"
        />
      )}
      {points.map(({ stop, x, y }) => (
        <g key={stop.id}>
          <circle cx={x} cy={y} r="17" fill="var(--mantine-color-blue-6)" />
          <text x={x} y={y + 5} textAnchor="middle" fill="white" fontSize="13">
            {stop.visit_order}
          </text>
          <text x={x} y={y + 37} textAnchor="middle" fontSize="11">
            {stop.locality.slice(0, 8)}
          </text>
        </g>
      ))}
    </svg>
  )
}
