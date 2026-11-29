import { Head, Link, router } from '@inertiajs/react'
import { useState } from 'react'
import { Button, Group, NativeSelect, Paper, Table, Text, TextInput, Title } from '@mantine/core'
import { Plus, Search, Upload } from 'lucide-react'
import { StatusBadge } from '../../components/ui'

type Order = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  status: string
  status_label: string
}

type Filters = {
  order_number: string
  product_id: string
  recipient_name: string
  status: string
  delivery_from: string
  delivery_to: string
}

type Pagination = { page: number; total_pages: number; total_count: number }

export default function OrdersIndex({
  orders,
  pagination,
  products,
  statuses,
  filters,
}: {
  orders: Order[]
  pagination: Pagination
  products: { id: number; label: string }[]
  statuses: { value: string; label: string }[]
  filters: Filters
}) {
  const [form, setForm] = useState<Filters>(filters)

  const search = (e: React.FormEvent) => {
    e.preventDefault()
    router.get('/orders', { ...form }, { preserveState: true })
  }

  const movePage = (page: number) => {
    router.get('/orders', { ...filters, page }, { preserveState: true })
  }

  const actionBtn = (href: string, label: string) => (
    <Button component={Link} href={href} size="xs" variant="subtle">
      {label}
    </Button>
  )

  return (
    <div>
      <Head title="注文一覧" />
      <Group justify="space-between" mb="lg">
        <Title order={2}>注文一覧</Title>
        <Group gap="sm">
          <Button component={Link} href="/orders/import" variant="default" leftSection={<Upload size={16} />}>
            CSV取り込み
          </Button>
          <Button component={Link} href="/orders/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        </Group>
      </Group>

      <Paper component="form" onSubmit={search} withBorder p="md" mb="lg" radius="md">
        <Group align="flex-end">
          <TextInput
            label="注文番号"
            value={form.order_number}
            onChange={(e) => setForm({ ...form, order_number: e.target.value })}
          />
          <NativeSelect
            label="商品"
            value={form.product_id}
            onChange={(e) => setForm({ ...form, product_id: e.target.value })}
            data={[
              { value: '', label: 'すべて' },
              ...products.map((p) => ({ value: String(p.id), label: p.label })),
            ]}
          />
          <TextInput
            label="出荷先名"
            value={form.recipient_name}
            onChange={(e) => setForm({ ...form, recipient_name: e.target.value })}
          />
          <NativeSelect
            label="ステータス"
            value={form.status}
            onChange={(e) => setForm({ ...form, status: e.target.value })}
            data={[{ value: '', label: 'すべて' }, ...statuses]}
          />
          <TextInput
            label="配送予定日（から）"
            type="date"
            value={form.delivery_from}
            onChange={(e) => setForm({ ...form, delivery_from: e.target.value })}
          />
          <TextInput
            label="配送予定日（まで）"
            type="date"
            value={form.delivery_to}
            onChange={(e) => setForm({ ...form, delivery_to: e.target.value })}
          />
          <Button type="submit" variant="default" leftSection={<Search size={16} />}>
            検索
          </Button>
        </Group>
      </Paper>

      {orders.length === 0 ? (
        <Text c="dimmed">該当する注文がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>商品</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>出荷先</Table.Th>
                <Table.Th>配送予定日</Table.Th>
                <Table.Th>ステータス</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {orders.map((order) => (
                <Table.Tr key={order.id}>
                  <Table.Td>{order.order_number}</Table.Td>
                  <Table.Td>{order.product_label}</Table.Td>
                  <Table.Td>{order.quantity}</Table.Td>
                  <Table.Td>
                    {order.recipient_name}
                    <Text size="xs" c="dimmed">
                      {order.recipient_address}
                    </Text>
                    {order.recipient_phone && (
                      <Text size="xs" c="dimmed">
                        {order.recipient_phone}
                      </Text>
                    )}
                  </Table.Td>
                  <Table.Td>{order.delivery_date}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={order.status} label={order.status_label} />
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {order.status === 'pending' && actionBtn(`/orders/${order.id}/allocation`, '引当')}
                      {order.status === 'allocated' && (
                        <>
                          {actionBtn(`/orders/${order.id}/allocation`, '引当内容')}
                          {actionBtn(`/orders/${order.id}/delivery_slip`, '伝票')}
                          {actionBtn(`/orders/${order.id}/shipment`, '出庫')}
                        </>
                      )}
                      {actionBtn(`/orders/${order.id}/edit`, '編集')}
                      <Button
                        size="xs"
                        variant="subtle"
                        color="red"
                        onClick={() => {
                          if (window.confirm(`注文「${order.order_number}」を削除しますか？`)) {
                            router.delete(`/orders/${order.id}`)
                          }
                        }}
                      >
                        削除
                      </Button>
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Paper>
      )}

      <Group mt="md" gap="sm">
        <Text size="sm" c="dimmed">
          全{pagination.total_count}件 / {pagination.page}ページ目（全{pagination.total_pages}ページ）
        </Text>
        <Button size="xs" variant="subtle" disabled={pagination.page <= 1} onClick={() => movePage(pagination.page - 1)}>
          前へ
        </Button>
        <Button
          size="xs"
          variant="subtle"
          disabled={pagination.page >= pagination.total_pages}
          onClick={() => movePage(pagination.page + 1)}
        >
          次へ
        </Button>
      </Group>
    </div>
  )
}
