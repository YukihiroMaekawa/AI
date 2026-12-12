import { Table, Text } from '@mantine/core'

// 一覧の明細サマリー列。商品名と数量を明細ごとに縦に並べる2列分を返す
// （注文・入庫予定・発注の一覧で共用）
export default function LineSummaryCells({
  lines,
}: {
  lines: { product_label: string; quantity: number }[]
}) {
  return (
    <>
      <Table.Td>
        {lines.map((line, i) => (
          <Text key={i} size="sm">
            {line.product_label}
          </Text>
        ))}
      </Table.Td>
      <Table.Td>
        {lines.map((line, i) => (
          <Text key={i} size="sm">
            {line.quantity}
          </Text>
        ))}
      </Table.Td>
    </>
  )
}
