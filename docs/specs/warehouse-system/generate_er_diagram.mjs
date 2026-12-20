// ER図（er-diagram.md）を db/schema.rb とモデルの belongs_to から機械的に生成する。
//
// 使い方（リポジトリ直下で実行）:
//   node docs/specs/warehouse-system/generate_er_diagram.mjs
//
// テーブルを追加したら、下の DOMAINS に領域を割り当てて再実行すること。
// 割り当て漏れ・存在しないテーブルへの割り当てがあるとエラーで止まる。
import { readFileSync, writeFileSync, readdirSync } from 'node:fs'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..', '..')
const OUTPUT = join(ROOT, 'docs/specs/warehouse-system/er-diagram.md')

// 領域の分け方。新しいテーブルは必ずどれか1つに割り当てる。
const DOMAINS = [
  {
    title: '商品・在庫',
    note: '商品企画 > 商品 > 商品特性（販売用商品CD・SKU）／商品戸籍（SKU単位の属性）と、倉庫 > ロケーション > 棚 > 在庫。',
    tables: [
      'product_plans', 'products', 'product_variants', 'product_registries',
      'product_variant_stocks', 'warehouses', 'locations', 'shelves', 'stocks',
      'stock_movements', 'stock_disposals', 'disposal_reasons', 'stocktakings',
      'stocktaking_lines', 'shortage_simulation_runs', 'shortage_simulation_results',
    ],
  },
  {
    title: '注文・出荷・返品・入金',
    note: '注文登録から引当・箱割り・出庫・返品、売上計上、カード決済と入金照合まで。',
    tables: [
      'orders', 'order_lines', 'allocations', 'packing_runs', 'shipment_boxes',
      'shipment_box_items', 'shipment_box_inserts', 'packing_insert_settings',
      'packing_insert_setting_items', 'shipment_returns', 'return_reasons',
      'sales_records', 'card_payment_histories', 'order_payments',
      'payment_receipts', 'payment_import_files', 'payment_import_rows',
    ],
  },
  {
    title: '仕入・入庫・請求',
    note: '仕入先、発注、入庫予定、締め日ごとの支払い通知。仮想通貨の支払い先もここ。',
    tables: [
      'suppliers', 'supplier_payment_destinations', 'purchase_orders',
      'purchase_order_lines', 'inbound_schedules', 'inbound_schedule_lines',
      'supplier_payment_notices', 'supplier_payment_notice_lines',
    ],
  },
  {
    title: '配送・トラック',
    note: '自社配送のトラック、車両端末、ドライバー、配送エリア、定型文メッセージ、通話、走行距離。',
    tables: [
      'trucks', 'vehicle_terminals', 'drivers', 'driver_sessions', 'areas',
      'area_components', 'warehouse_areas', 'admin_message_templates',
      'driver_message_templates', 'truck_messages', 'truck_calls',
      'truck_mileage_entries', 'truck_purchase_orders',
    ],
  },
  {
    title: '顧客・ポイント・クーポン・問い合わせ',
    note: '顧客マスター、ポイントの付与・利用・失効、クーポン、メール通知、問い合わせ。',
    tables: [
      'customers', 'point_transactions', 'point_lots', 'point_lot_consumptions',
      'point_expiry_notices', 'point_adjustment_requests', 'coupons',
      'coupon_customers', 'product_variant_coupons', 'customer_mail_campaigns',
      'customer_mail_deliveries', 'inquiries', 'inquiry_messages',
    ],
  },
  {
    title: 'チケット',
    note: 'アーティストと会場のマスター、発券。企画・商品・特性・戸籍は商品・在庫の領域を参照。',
    tables: ['artists', 'venues', 'ticket_issuances'],
  },
  {
    title: '申請・承認・AI',
    note: 'AIエージェントの申請と人の承認、AIアシスタントの会話・操作提案・定期レポート・異常検知。',
    tables: [
      'ai_agent_requests', 'ai_conversations', 'ai_messages',
      'ai_operation_proposals', 'ai_weekly_reports', 'ai_anomaly_explanations',
    ],
  },
  {
    title: '認証・権限・監査・基盤',
    note: 'ユーザーとロール権限、監査ログ、バッチ、Webhook、Active Storage、GoodJob。',
    tables: [
      'users', 'roles', 'role_permissions', 'audit_logs', 'batch_runs',
      'webhooks', 'webhook_deliveries', 'webhook_delivery_attempts',
      'active_storage_blobs', 'active_storage_attachments',
      'active_storage_variant_records', 'good_jobs', 'good_job_batches',
      'good_job_executions', 'good_job_processes', 'good_job_settings',
      'good_job_concurrency_claims',
    ],
  },
]

// 領域図に載せる主要カラムの判定。PKと参照カラムは常に出す。
const MAJOR_COLUMN = /(^|_)(code|name|number|status|state|kind|type|direction|amount|price|total|quantity|points|email|title|capacity|priority|date|at|on)$/
const HIDDEN_COLUMN = /(password|token|digest|secret|encrypted)/
const MAX_MAJOR_COLUMNS = 14

function parseSchema() {
  const schema = readFileSync(join(ROOT, 'db/schema.rb'), 'utf8')
  const version = schema.match(/define\(version: ([\d_]+)\)/)[1]
  const tables = new Map()
  let current = null
  for (const line of schema.split('\n')) {
    const tableMatch = line.match(/^\s*create_table "([^"]+)"/)
    if (tableMatch) {
      current = { name: tableMatch[1], columns: [], uniqueSingleIndexes: new Set() }
      tables.set(current.name, current)
      continue
    }
    if (!current) continue
    const columnMatch = line.match(/^\s*t\.(\w+) "([^"]+)"(.*)$/)
    if (columnMatch && columnMatch[1] !== 'check_constraint') {
      current.columns.push({
        type: columnMatch[1],
        name: columnMatch[2],
        notNull: columnMatch[3].includes('null: false'),
      })
      continue
    }
    const indexMatch = line.match(/^\s*t\.index \["([^"]+)"\].*unique: true(?!.*where:)/)
    if (indexMatch) current.uniqueSingleIndexes.add(indexMatch[1])
  }
  const foreignKeys = []
  for (const match of schema.matchAll(/add_foreign_key "([^"]+)", "([^"]+)"(?:, column: "([^"]+)")?/g)) {
    foreignKeys.push({
      child: match[1],
      parent: match[2],
      column: match[3] ?? `${singularize(match[2])}_id`,
    })
  }
  return { version, tables, foreignKeys }
}

function singularize(word) {
  if (word === 'shelves') return 'shelf'
  if (word.endsWith('ies')) return `${word.slice(0, -3)}y`
  if (/(sses|xes|zes|ches|shes)$/.test(word)) return word.slice(0, -2)
  if (word.endsWith('s')) return word.slice(0, -1)
  return word
}

function pluralize(word) {
  if (word.endsWith('y') && !/[aeiou]y$/.test(word)) return `${word.slice(0, -1)}ies`
  if (/(s|x|ch|sh)$/.test(word)) return `${word}es`
  return `${word}s`
}

function underscore(camel) {
  return camel
    .replace(/([A-Z]+)([A-Z][a-z])/g, '$1_$2')
    .replace(/([a-z\d])([A-Z])/g, '$1_$2')
    .toLowerCase()
}

function tableNameForClass(className) {
  return pluralize(underscore(className.split('::').at(-1)))
}

// モデルの belongs_to / has_one を拾う。FK制約のない参照（shelf_id など）を補うため。
function parseAssociations(tables) {
  const belongsTo = []
  const hasOne = []
  const modelDir = join(ROOT, 'app/models')
  for (const file of readdirSync(modelDir).filter((name) => name.endsWith('.rb'))) {
    const source = readFileSync(join(modelDir, file), 'utf8')
    const classMatch = source.match(/^class (\w+) < ApplicationRecord/m)
    if (!classMatch) continue
    const table = tableNameForClass(classMatch[1])
    if (!tables.has(table)) continue
    for (const line of source.split('\n')) {
      const belongs = line.match(/^\s*belongs_to :(\w+)(.*)$/)
      if (belongs && !belongs[2].includes('polymorphic: true')) {
        const className = belongs[2].match(/class_name: "([^"]+)"/)?.[1]
        const foreignKey = belongs[2].match(/foreign_key: :(\w+)/)?.[1]
        belongsTo.push({
          child: table,
          parent: tableNameForClass(className ?? camelize(belongs[1])),
          column: foreignKey ?? `${belongs[1]}_id`,
          optional: belongs[2].includes('optional: true'),
          label: belongs[1],
        })
      }
      const one = line.match(/^\s*has_one :(\w+)(.*)$/)
      if (one && !one[2].includes('through:')) {
        const className = one[2].match(/class_name: "([^"]+)"/)?.[1]
        hasOne.push({ parent: table, child: tableNameForClass(className ?? camelize(one[1])) })
      }
    }
  }
  return { belongsTo, hasOne }
}

function camelize(snake) {
  return snake.split('_').map((part) => part[0].toUpperCase() + part.slice(1)).join('')
}

function buildRelations(tables, foreignKeys, associations) {
  const relations = new Map()
  const key = (child, column) => `${child}.${column}`
  for (const fk of foreignKeys) {
    relations.set(key(fk.child, fk.column), { ...fk, label: fk.column.replace(/_id$/, ''), source: 'FK制約' })
  }
  for (const assoc of associations.belongsTo) {
    if (!tables.has(assoc.parent)) continue
    const existing = relations.get(key(assoc.child, assoc.column))
    if (existing) {
      existing.label = assoc.label
      existing.optional = assoc.optional
    } else if (tables.get(assoc.child).columns.some((c) => c.name === assoc.column)) {
      relations.set(key(assoc.child, assoc.column), { ...assoc, source: 'belongs_to' })
    }
  }
  for (const relation of relations.values()) {
    const childTable = tables.get(relation.child)
    const column = childTable.columns.find((c) => c.name === relation.column)
    relation.required = column ? column.notNull && !relation.optional : !relation.optional
    relation.oneToOne =
      childTable.uniqueSingleIndexes.has(relation.column) ||
      associations.hasOne.some((one) => one.parent === relation.parent && one.child === relation.child)
  }
  return [...relations.values()].sort((a, b) =>
    `${a.parent} ${a.child} ${a.column}`.localeCompare(`${b.parent} ${b.child} ${b.column}`),
  )
}

function unresolvedReferences(tables, relations) {
  const resolved = new Set(relations.map((r) => `${r.child}.${r.column}`))
  const unresolved = []
  for (const table of tables.values()) {
    for (const column of table.columns) {
      if (column.name.endsWith('_id') && !resolved.has(`${table.name}.${column.name}`)) {
        unresolved.push(`${table.name}.${column.name}`)
      }
    }
  }
  return unresolved
}

function entityBlock(table, relations, { majorColumns }) {
  const lines = [`    ${table.name} {`, '        bigint id PK']
  if (majorColumns) {
    const referenceColumns = new Set(
      relations.filter((r) => r.child === table.name).map((r) => r.column),
    )
    const selected = table.columns.filter(
      (column) =>
        column.name !== 'id' &&
        column.name !== 'created_at' &&
        column.name !== 'updated_at' &&
        !HIDDEN_COLUMN.test(column.name) &&
        (referenceColumns.has(column.name) || MAJOR_COLUMN.test(column.name)),
    )
    for (const column of selected.slice(0, MAX_MAJOR_COLUMNS)) {
      const marks = [referenceColumns.has(column.name) ? 'FK' : null, column.notNull ? null : '任意']
        .filter(Boolean)
        .join(' ')
      lines.push(`        ${column.type} ${column.name}${marks ? ` "${marks}"` : ''}`)
    }
  }
  lines.push('    }')
  return lines.join('\n')
}

function relationLine(relation) {
  const parentSide = relation.required ? '||' : '|o'
  const childSide = relation.oneToOne ? 'o|' : 'o{'
  return `    ${relation.parent} ${parentSide}--${childSide} ${relation.child} : "${relation.label}"`
}

function diagram(tableNames, tables, relations, options) {
  const inScope = new Set(tableNames)
  const scopedRelations = relations.filter((r) => inScope.has(r.child))
  const neighborNames = [...new Set(scopedRelations.map((r) => r.parent).filter((p) => !inScope.has(p)))]
  const entities = [
    ...tableNames.map((name) => entityBlock(tables.get(name), relations, options)),
    // 他領域のテーブルは接続先が分かるよう主キーだけのスタブで出す。
    ...neighborNames.map((name) => entityBlock(tables.get(name), relations, { majorColumns: false })),
  ]
  return ['```mermaid', 'erDiagram', ...entities, ...scopedRelations.map(relationLine), '```'].join('\n')
}

function validate(tables, relations) {
  const assigned = DOMAINS.flatMap((domain) => domain.tables)
  const duplicates = assigned.filter((name, index) => assigned.indexOf(name) !== index)
  const unassigned = [...tables.keys()].filter((name) => !assigned.includes(name))
  const unknown = assigned.filter((name) => !tables.has(name))
  const problems = [
    duplicates.length && `領域の重複割り当て: ${duplicates.join(', ')}`,
    unassigned.length && `領域未割り当て: ${unassigned.join(', ')}`,
    unknown.length && `存在しないテーブル: ${unknown.join(', ')}`,
  ].filter(Boolean)
  if (problems.length) throw new Error(problems.join('\n'))
  for (const relation of relations) {
    if (!tables.has(relation.parent) || !tables.has(relation.child)) {
      throw new Error(`関連の参照先が存在しない: ${relation.child}.${relation.column} -> ${relation.parent}`)
    }
    if (!tables.get(relation.child).columns.some((column) => column.name === relation.column)) {
      throw new Error(`関連のカラムが存在しない: ${relation.child}.${relation.column}`)
    }
  }
}

function main() {
  const { version, tables, foreignKeys } = parseSchema()
  const associations = parseAssociations(tables)
  const relations = buildRelations(tables, foreignKeys, associations)
  validate(tables, relations)
  const unresolved = unresolvedReferences(tables, relations)
  const fkOnly = relations.filter((r) => r.source === 'FK制約').length

  const sections = [
    '# ER図',
    '',
    'モデル（テーブル）と関連の設計書です。全体を1枚にした図と、領域ごとに分けた図の両方を載せています。',
    '',
    `- 対象: ${tables.size}テーブル、関連${relations.length}件（うちFK制約${foreignKeys.length}件、FK制約がなくモデルの \`belongs_to\` で補った関連${relations.length - fkOnly}件）`,
    `- スキーマバージョン: \`${version}\``,
    '- 生成方法: `db/schema.rb` のテーブル・カラム・外部キーと、モデルの `belongs_to` / `has_one` から機械的に生成しています。手書きではないので、スキーマを変えたら再生成してください。',
    '- 再生成: リポジトリ直下で `node docs/specs/warehouse-system/generate_er_diagram.mjs` を実行します。テーブルを追加した場合は、スクリプト内の `DOMAINS` に領域を割り当ててから実行してください（割り当て漏れがあるとエラーで止まります）。',
    '',
    '## 読み方',
    '',
    '- 全体図はテーブルと関連の中心で、属性は主キーだけです。全体像と接続先の確認用です。',
    '- 領域図は主要カラム付きです。主要カラムは主キー、参照カラム、コード・名称・状態・金額・数量・日付など業務上重要なものに絞り、1テーブル最大14件まで載せています。全カラムは `db/schema.rb` と [data-model.md](./data-model.md) を見てください。',
    '- パスワード・トークン・ダイジェスト系のカラムは図に載せていません。',
    '- 関連の記号は、親側が `||` なら必須（NOT NULL）、`|o` なら任意（NULL可）です。子側が `o{` なら複数、`o|` なら1件まで（ユニーク制約または `has_one`）です。ラベルは参照名です。',
    '- 領域図で他領域のテーブルは、接続先が分かるよう主キーだけのスタブで出しています。',
    '',
    '## 全体図',
    '',
    diagram([...tables.keys()].sort(), tables, relations, { majorColumns: false }),
    '',
    '## 領域ごとの図',
  ]

  for (const domain of DOMAINS) {
    sections.push(
      '',
      `### ${domain.title}（${domain.tables.length}テーブル）`,
      '',
      domain.note,
      '',
      diagram(domain.tables, tables, relations, { majorColumns: true }),
    )
  }

  sections.push(
    '',
    '## 図に含めていない参照',
    '',
    '次の `_id` カラムは、ポリモーフィック参照・外部サービスのID・GoodJob内部の参照のため、関連として図に引いていません。',
    '',
    ...unresolved.map((name) => `- \`${name}\``),
    '',
  )

  writeFileSync(OUTPUT, sections.join('\n'))
  console.log(`tables=${tables.size} relations=${relations.length} fk=${foreignKeys.length} unresolved=${unresolved.length}`)
  console.log(`wrote ${OUTPUT}`)
}

main()
