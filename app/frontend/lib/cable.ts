import { createConsumer, type Consumer } from '@rails/actioncable'
import type { BatchRun } from '../pages/batches/indexView'
import type { TruckMessage } from '../pages/truck_messages/index'
import type { Truck } from '../pages/truck_tracking/indexView'
import type { AuditLogEntry } from '../pages/audit_logs/indexView'

let consumer: Consumer | null = null

function getConsumer(): Consumer {
  consumer ??= createConsumer()
  return consumer
}

// バッチの状態遷移（受付・処理中・完了・失敗）の配信を購読する。
// 戻り値は購読解除関数。接続できない環境では何も届かないだけで、
// 画面は初期表示データのまま動作する。
// onConnected は購読が確立したタイミングで呼ばれ、呼び出し側はその時点の
// 最新状態を1回だけ取り直して、購読前に起きた遷移の取りこぼしを埋める。
export function subscribeBatchRuns(
  onBatch: (batch: BatchRun) => void,
  onConnected?: () => void,
): () => void {
  const subscription = getConsumer().subscriptions.create(
    { channel: 'BatchRunsChannel' },
    {
      connected() {
        onConnected?.()
      },
      received(data: { batch: BatchRun }) {
        onBatch(data.batch)
      },
    },
  )
  return () => subscription.unsubscribe()
}

export function subscribeTruckMessages(
  vehicleTerminalId: number,
  onMessage: (message: TruckMessage) => void,
  onStopped?: (stopped: boolean) => void,
): () => void {
  const subscription = getConsumer().subscriptions.create(
    { channel: 'TruckMessagesChannel', vehicle_terminal_id: vehicleTerminalId },
    {
      received(data: { message?: TruckMessage; stopped?: boolean }) {
        if (data.message) onMessage(data.message)
        if (typeof data.stopped === 'boolean') onStopped?.(data.stopped)
      },
    },
  )
  return () => subscription.unsubscribe()
}

export function subscribeTruckTracking(
  onTruck: (truck: Truck) => void,
  onConnected?: () => void,
): () => void {
  const subscription = getConsumer().subscriptions.create(
    { channel: 'TruckTrackingChannel' },
    {
      connected() {
        onConnected?.()
      },
      received(data: { truck?: Truck }) {
        if (data.truck) onTruck(data.truck)
      },
    },
  )
  return () => subscription.unsubscribe()
}

export function subscribeElasticsearchAuditLogs(
  filters: {
    query: string
    feature: string
    channel: string
    date_from: string
    date_to: string
  },
  onLog: (log: AuditLogEntry) => void,
): () => void {
  const subscription = getConsumer().subscriptions.create(
    {
      channel: 'AuditLogs::ElasticsearchChannel',
      query: filters.query,
      feature: filters.feature,
      filter_channel: filters.channel,
      date_from: filters.date_from,
      date_to: filters.date_to,
    },
    {
      received(data: { log?: AuditLogEntry }) {
        if (data.log) onLog(data.log)
      },
    },
  )
  return () => subscription.unsubscribe()
}
