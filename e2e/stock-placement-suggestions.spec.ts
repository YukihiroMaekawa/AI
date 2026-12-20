import { expect, test } from './fixtures'
import { acceptDialogs } from './helpers'

test.describe('在庫配置提案', () => {
  test('出荷実績のあるSKUの配置提案を確認して棚移動できる', async ({ page }) => {
    acceptDialogs(page)
    await page.goto('/stock_placement_suggestions')
    await expect(page.getByRole('heading', { name: '在庫配置提案' })).toBeVisible()

    const suggestionRows = page.locator('main table tbody tr')
    const firstSuggestion = suggestionRows.filter({ hasText: 'E2E-001' }).first()
    await expect(firstSuggestion).toBeVisible()
    await expect(firstSuggestion).toContainText('E2E通常商品')
    await expect(firstSuggestion.getByRole('button', { name: '棚移動を確定' })).toBeVisible()
    await page.screenshot({
      path: 'docs/manual/images/116-stock-placement-suggestions.png',
      fullPage: true,
    })

    const originalCount = await suggestionRows.count()
    await firstSuggestion.getByRole('button', { name: '棚移動を確定' }).click()
    await expect.poll(() => suggestionRows.count()).toBe(originalCount - 1)
  })
})
