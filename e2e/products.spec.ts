import { test, expect } from './fixtures'
import { acceptDialogs, clickLink, field, row, selectField } from './helpers'

const tokyoDateTime = (offsetHours: number) =>
  new Date(Date.now() + offsetHours * 60 * 60 * 1000 + 9 * 60 * 60 * 1000)
    .toISOString()
    .slice(0, 16)

test.describe('商品マスター', () => {
  test('シード商品に容積率と配送バッジが表示される', async ({ page }) => {
    await page.goto('/products')
    await expect(row(page, 'E2E-001')).toContainText('20（1箱5個まで）')
    await expect(row(page, 'E2E-MAIL').getByText('メール便', { exact: true })).toBeVisible()
    await expect(row(page, 'E2E-COOL').getByText('クール便', { exact: true })).toBeVisible()
  })

  test('色×サイズの特性を複数登録すると一覧に表示される（梱包サイズ・容積率・配送フラグつき）', async ({
    page,
  }) => {
    const code = `E2E-P-${Date.now()}`
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E登録テスト商品')
    await field(page, '販売用商品CD').fill(`${code}-1`)
    await field(page, 'SKU').fill(`${code}-SKU`)
    await field(page, '色').fill('白')
    await field(page, 'サイズ').fill('100')
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('300')
    await selectField(page, '梱包サイズ区分').selectOption({ label: '200' })
    await field(page, '販売金額（税抜・円）').fill('1500')
    await selectField(page, '消費税率').selectOption({ label: '8%' })
    await field(page, '容積率（箱の容量100に対する1個の割合、1〜100）').fill('25')
    await page.getByText('メール便対応', { exact: true }).click()
    await page.getByRole('button', { name: '商品特性を追加' }).click()
    await field(page, '販売用商品CD').nth(1).fill(`${code}-2`)
    await field(page, 'SKU').nth(1).fill(`${code}-SKU2`)
    await field(page, '色').nth(1).fill('白')
    await field(page, 'サイズ').nth(1).fill('110')
    await field(page, 'カテゴリ').nth(1).fill('食品')
    await field(page, '重量（g）').nth(1).fill('330')
    await field(page, '販売金額（税抜・円）').nth(1).fill('1600')
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(row(page, code)).toContainText(`${code}-1`)
    await expect(row(page, code)).toContainText(`${code}-2`)
    await expect(row(page, code)).toContainText('25（1箱4個まで）')
    await expect(row(page, code)).toContainText('梱包サイズ200')
    await expect(row(page, code)).toContainText('梱包サイズ100')
    await expect(row(page, code)).toContainText('1,500円（8%）')
    await expect(row(page, code)).toContainText('1,600円')
    await expect(row(page, code).getByText('メール便')).toBeVisible()
  })

  test('割れ物・危険物フラグつきで登録すると一覧にバッジが表示され、絞り込める', async ({
    page,
  }) => {
    const code = `E2E-H-${Date.now()}`
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E危険物テスト商品')
    await field(page, '販売用商品CD').fill(code)
    await field(page, 'SKU').fill(code)
    await field(page, 'カテゴリ').fill('化学品')
    await field(page, '重量（g）').fill('500')
    await page.getByText('割れ物', { exact: true }).click()
    await page.getByText('危険物', { exact: true }).click()
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(row(page, code).getByText('割れ物', { exact: true })).toBeVisible()
    await expect(row(page, code).getByText('危険物', { exact: true })).toBeVisible()

    await page.getByText('危険物のみ', { exact: true }).click()
    await page.getByRole('button', { name: '検索' }).click()
    await expect(row(page, code)).toBeVisible()
    await expect(page.getByText('E2E-001')).toHaveCount(0)
  })

  test('商品画像をアップロードすると一覧にサムネイルが表示される', async ({ page }) => {
    const code = `E2E-IMG-${Date.now()}`
    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(code)
    await field(page, '商品名').fill('E2E画像テスト商品')
    await field(page, '販売用商品CD').fill(code)
    await field(page, 'SKU').fill(code)
    await field(page, 'カテゴリ').fill('食品')
    await field(page, '重量（g）').fill('100')
    await page.locator('input[type="file"]').setInputFiles('spec/fixtures/files/product.png')
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(
      row(page, code).getByRole('img', { name: 'E2E画像テスト商品の画像' }),
    ).toBeVisible()
  })

  test('アーティスト・会場・チケット企画・公演商品を登録できる', async ({ page }) => {
    const suffix = Date.now()
    const artistCode = `E2E-ART-${suffix}`
    const venueCode = `E2E-VEN-${suffix}`
    const tourCode = `E2E-TOUR-${suffix}`
    const salesUnitCode = 'FC'
    const planCode = `${tourCode}-${salesUnitCode}`
    const productCode = `E2E-TICKET-${suffix}`

    await page.goto('/artists')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/artists/new')
    await field(page, 'アーティストコード').fill(artistCode)
    await field(page, '名称').fill('E2Eサンプルバンド')
    await page.getByRole('button', { name: '登録する' }).click()

    await page.goto('/venues')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/venues/new')
    await field(page, '会場コード').fill(venueCode)
    await field(page, '名称').fill('E2E東京ドーム')
    await page.getByRole('button', { name: '登録する' }).click()

    await page.goto('/seats')
    for (const seatNumber of [1, 2]) {
      await clickLink(page.getByRole('link', { name: '新規登録' }), '**/seats/new')
      await field(page, '会場').selectOption({ label: `${venueCode} E2E東京ドーム` })
      await field(page, '座席種別').fill('アリーナA')
      await field(page, '列').fill('1')
      await field(page, '番号').fill(String(seatNumber))
      if (seatNumber === 1) {
        await page.screenshot({
          path: 'docs/manual/images/126-seat-new.png',
          fullPage: true,
        })
      }
      await page.getByRole('button', { name: '登録する' }).click()
      await page.waitForURL('**/seats')
    }
    await expect(row(page, 'アリーナA 1列1番')).toBeVisible()
    await page.screenshot({ path: 'docs/manual/images/126-seats.png', fullPage: true })
    await clickLink(
      row(page, 'アリーナA 1列2番').getByRole('link', { name: '編集' }),
      '**/seats/*/edit',
    )
    await page.screenshot({ path: 'docs/manual/images/126-seat-edit.png', fullPage: true })
    await field(page, '番号').fill('3')
    await page.getByRole('button', { name: '更新する' }).click()
    await page.waitForURL('**/seats')
    await expect(row(page, 'アリーナA 1列3番')).toBeVisible()

    await page.goto('/tours')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/tours/new')
    await field(page, 'ツアーコード').fill(tourCode)
    await field(page, '名称').fill('E2E夏のフェス')
    await page.getByRole('button', { name: '登録する' }).click()

    await page.goto('/sales_units')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/sales_units/new')
    await field(page, 'ツアー').selectOption({ label: `${tourCode} E2E夏のフェス` })
    await field(page, '販売単位コード').fill(salesUnitCode)
    await field(page, '名称').fill('ファンクラブ先行')
    await field(page, '販売方法').selectOption({ label: '先着' })
    await field(page, '申込時の席種指定').selectOption({ label: '指定可能' })
    await field(page, '申込開始日時').fill(tokyoDateTime(-1))
    await field(page, '申込締切日時').fill(tokyoDateTime(24))
    await field(page, '抽選日時').fill(tokyoDateTime(25))
    await field(page, '入金期限').fill(tokyoDateTime(48))
    await field(page, 'チケット価格（円）').fill('12000')
    await field(page, '対象者').fill('ファンクラブ会員')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, salesUnitCode)).toContainText('E2E夏のフェス')
    await page.screenshot({
      path: 'docs/manual/images/120-tour-sales-unit.png',
      fullPage: true,
    })

    const performanceCode = `E2E-PERF-${suffix}`
    await page.goto('/performances')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/performances/new')
    await field(page, 'ツアー').selectOption({ label: `${tourCode} E2E夏のフェス` })
    await field(page, '会場').selectOption({ label: `${venueCode} E2E東京ドーム` })
    await field(page, '公演コード').fill(performanceCode)
    await field(page, '公演日時').fill(tokyoDateTime(24 * 10))
    await field(page, 'チケット定員').fill('4')
    await page.getByRole('button', { name: '登録する' }).click()
    await expect(row(page, performanceCode)).toBeVisible()

    await page.goto('/product_plans')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/product_plans/new')
    await field(page, '販売区分').selectOption({ label: 'チケット販売' })
    await field(page, '販売単位').selectOption({ label: `${planCode} ファンクラブ先行` })
    await field(page, 'アーティスト').selectOption({ label: `${artistCode} E2Eサンプルバンド` })
    await field(page, '発券方式').selectOption({ label: 'QRコード' })
    await field(page, '名称').fill('2026年 夏ツアー')
    await page.getByRole('button', { name: '登録する' }).click()

    await page.goto('/products')
    await clickLink(page.getByRole('link', { name: '新規登録' }), '**/products/new')
    await field(page, '商品コード').fill(productCode)
    await field(page, '商品名').fill('東京公演 8月1日')
    await field(page, '商品企画').selectOption({ label: `${planCode} 2026年 夏ツアー` })
    await field(page, '会場').selectOption({ label: `${venueCode} E2E東京ドーム` })
    await field(page, '販売用商品CD').fill(`${productCode}-S`)
    await field(page, 'SKU').fill(`${productCode}-SKU`)
    await page.getByText('在庫管理対象外のチケット', { exact: true }).click()
    await field(page, 'チケット種別').fill('S席')
    await field(page, '販売金額（税抜・円）').fill('12000')
    await page.getByRole('button', { name: '登録する' }).click()

    await expect(row(page, productCode)).toContainText('東京公演 8月1日')
    await expect(row(page, productCode)).toContainText('S席')
    await expect(row(page, productCode)).toContainText('12,000円')
    await page.screenshot({
      path: 'docs/manual/images/119-ticket-sales-product.png',
      fullPage: true,
    })

    await page.goto('/ticket_applications')
    await field(page, '販売単位').selectOption({
      label: `${tourCode}-${salesUnitCode} ファンクラブ先行（先着）`,
    })
    await field(page, '顧客').selectOption({
      label: 'E2E-CUS E2E顧客（ポイント残高 100pt）',
    })
    await field(page, '枚数（1申込4枚まで）').fill('2')
    await field(page, '希望順位 1').selectOption({ index: 1 })
    await field(page, 'チケット種別').selectOption({ index: 1 })
    await field(page, '座席種別（任意）').selectOption({ label: 'アリーナA' })
    await page.getByRole('button', { name: '申込を登録' }).click()
    const application = row(page, 'E2E-CUS E2E顧客')
    await expect(application).toContainText('当選')
    await application.getByRole('button', { name: '入金確認' }).click()
    await expect(application).toContainText('入金済み')
    await field(page, '同行者名（1行に1名）').fill('E2E同行者')
    await application.getByRole('button', { name: '保存' }).click()
    await expect(application).toContainText('E2E同行者')
    await page.screenshot({
      path: 'docs/manual/images/121-ticket-lottery.png',
      fullPage: true,
    })

    const orderNumber = (await application.locator('td').nth(7).textContent())?.trim()
    expect(orderNumber).toMatch(/^TKT-/)
    await page.goto('/orders')
    await field(page, '注文番号').fill(orderNumber!)
    await page.getByRole('button', { name: '検索' }).click()
    const order = row(page, orderNumber!)
    await expect(order.getByRole('button', { name: '発券済みにする' })).toBeVisible()
    acceptDialogs(page, /チケットを発券済みにしますか/)
    await order.getByRole('button', { name: '発券済みにする' }).click()
    await expect(order).toContainText('発券済')
    await expect(order.getByRole('button', { name: '引当' })).toHaveCount(0)
    await expect(order.getByRole('button', { name: '出庫' })).toHaveCount(0)
    await clickLink(
      order.getByRole('link', { name: '発券情報（2枚）' }),
      /\/orders\/\d+\/ticket_issuances/,
    )
    await expect(page.getByText(/^座席:/)).toHaveCount(2)
    await expect(page.getByText('座席: アリーナA 1列1番')).toBeVisible()
    await expect(page.getByText('座席: アリーナA 1列3番')).toBeVisible()
    await expect(page.getByRole('img', { name: 'S席のQRコード' })).toHaveCount(2)
    await expect(page.getByText(/発券コード:/)).toHaveCount(2)
    await page.screenshot({
      path: 'docs/manual/images/127-ticket-issuances.png',
      fullPage: true,
    })
    const issuanceCode = await page
      .getByText(/^発券コード:/)
      .first()
      .textContent()
    const ticketCode = issuanceCode?.replace('発券コード:', '').trim()
    expect(ticketCode).toBeTruthy()

    await page.goto('/ticket_check_ins')
    await page.locator('main').getByRole('textbox', { name: 'チケットQRコード' }).fill(ticketCode!)
    await page.getByRole('button', { name: '入場を記録' }).click()
    await expect(page.getByText('入場を記録しました')).toBeVisible()
    await expect(row(page, productCode)).toContainText('1人')
    await page.screenshot({
      path: 'docs/manual/images/120-ticket-check-in.png',
      fullPage: true,
    })
  })

  test('CSV取り込みはバッチとして開始される', async ({ page }) => {
    const code = `E2E-CSV-${Date.now()}`
    const csv = [
      'product_code,product_name,product_plan_code,product_plan_name,artist_code,sales_type,ticket_issuance_method,sales_start_on,sales_end_on,venue_code,sales_code,sku,color,size,ticket_type,price,tax_rate,category,weight_grams,packing_type,packaging_size,mail_delivery,cool_delivery,hazardous,fragile,volume_rate,low_stock_threshold,default_supplier_code,coupon,subscription_delivery,artist_ticket',
      `${code},E2E CSV商品,,,,standard,,,,,${code}-1,${code}-SKU,白,100,,1500,10,食品,300,small,100,false,false,false,false,20,5,,false,true,false`,
      `${code},E2E CSV商品,,,,standard,,,,,${code}-2,${code}-SKU2,白,110,,1600,10,食品,330,small,100,false,false,false,false,20,5,,false,false,false`,
    ].join('\n')
    await page.goto('/products/import')
    await page.locator('input[type="file"]').setInputFiles({
      name: 'products.csv',
      mimeType: 'text/csv',
      buffer: Buffer.from(csv),
    })
    await page.getByRole('button', { name: '取り込む' }).click()
    // バッチ詳細画面に遷移し、種別が表示される
    await expect(page.getByText('商品CSV取り込み')).toBeVisible()
    await expect(page.getByText(/対象 - \//)).toBeVisible()
  })

  test('商品コード・販売用商品CD・SKUで検索できる', async ({ page }) => {
    await page.goto('/products')
    await field(page, '商品コード・販売用商品CD・SKU').fill('E2E-MAIL')
    await page.getByRole('button', { name: '検索' }).click()
    await expect(row(page, 'E2E-MAIL')).toBeVisible()
    await expect(page.getByText('E2E-001 E2E通常商品')).toHaveCount(0)
  })
})
