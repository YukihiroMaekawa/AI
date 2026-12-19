import { expect, test } from './fixtures'
import { gotoList, row } from './helpers'

test('payment receipt list displays imported receipts and filters them', async ({ page }) => {
  await gotoList(page, '/payment_receipts')

  await expect(page.getByRole('heading', { name: '入金一覧' })).toBeVisible()
  await expect(row(page, 'e2e-payment-receipt')).toContainText('E2E-ORD-PAYMENT-001')
  await expect(row(page, 'e2e-payment-receipt')).toContainText('未照合')

  await gotoList(page, '/payment_receipts', {
    payment_method: 'bank_transfer',
    match_status: 'unmatched',
  })
  await expect(row(page, 'e2e-payment-receipt')).toBeVisible()
})
