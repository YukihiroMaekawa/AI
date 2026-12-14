// @ts-check
import js from '@eslint/js'
import reactHooks from 'eslint-plugin-react-hooks'
import globals from 'globals'
import tseslint from 'typescript-eslint'

const statusComparisonMessage =
  'フロントエンドで status を直接比較しないでください。業務上の判定はサーバー側で行い、結果をフラグやラベルで受け取って表示してください。'

// form / data / filters などはユーザーが選択・入力した値であり、
// 業務オブジェクトの状態判定ではないため対象から外す。
const formValueObjectNames = 'form|data|filters|filter|search|query|params|values|input'
const statusComparisonRestrictions = [
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][left.type='MemberExpression'][left.computed=false][left.property.name='status']:not([left.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][right.type='MemberExpression'][right.computed=false][right.property.name='status']:not([right.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][left.type='MemberExpression'][left.computed=true][left.property.value='status']:not([left.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][right.type='MemberExpression'][right.computed=true][right.property.value='status']:not([right.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
]

export default tseslint.config(
  {
    ignores: ['node_modules/**', 'public/**', 'app/assets/**', 'storage/**', 'tmp/**', 'vendor/**'],
  },
  js.configs.recommended,
  ...tseslint.configs.recommended,
  {
    files: ['**/*.{ts,tsx}'],
    rules: {
      '@typescript-eslint/no-explicit-any': 'error',
      // 三項演算子の連鎖は小コンポーネント切り出し＋早期リターンへ寄せる
      // （ガード節徹底の機械的な担保。単独の三項は空状態表示等の慣用形として許可）
      'no-nested-ternary': 'error',
    },
  },
  {
    files: ['app/frontend/**/*.{ts,tsx}'],
    languageOptions: {
      globals: globals.browser,
    },
    rules: {
      'no-restricted-syntax': ['error', ...statusComparisonRestrictions],
    },
  },
  {
    files: ['e2e/**/*.ts', 'vite.config.ts'],
    languageOptions: {
      globals: globals.node,
    },
  },
  {
    // React Compiler 向けの追加ルールは採用せず、従来の2ルールに絞る
    files: ['app/frontend/**/*.{ts,tsx}'],
    plugins: {
      'react-hooks': reactHooks,
    },
    rules: {
      'react-hooks/rules-of-hooks': 'error',
      'react-hooks/exhaustive-deps': 'warn',
    },
  },
  {
    // View は表示専任。Link / Head のような宣言的な表示部品は許可し、
    // 通信・遷移・フォーム送信・props 取得はコンテナ側に寄せる。
    files: ['app/frontend/**/*View.tsx'],
    rules: {
      'no-restricted-imports': [
        'error',
        {
          paths: [
            {
              name: '@inertiajs/react',
              importNames: ['router', 'useForm', 'usePage', 'createInertiaApp'],
              message:
                'View コンポーネントでは通信・遷移・フォーム送信を行わないでください。コンテナ側で処理し、結果やコールバックを props で渡してください。',
            },
          ],
        },
      ],
      'no-restricted-syntax': ['error', ...statusComparisonRestrictions],
    },
  },
)
