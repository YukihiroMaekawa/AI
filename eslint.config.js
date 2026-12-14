// @ts-check
import js from '@eslint/js'
import reactHooks from 'eslint-plugin-react-hooks'
import globals from 'globals'
import tseslint from 'typescript-eslint'

const statusComparisonMessage =
  'フロントエンドで業務上の区分（status / warning_level / severity / result 等）を直接比較しないでください。判定はサーバー側で行い、結果をフラグやラベル・色で受け取って表示してください。'

// サーバーが判定した区分を表すプロパティ名。status 以外も同じ扱いにする
const businessCodeProperties = 'status|warning_level|severity|result'

// form / data / filters などはユーザーが選択・入力した値であり、
// 業務オブジェクトの状態判定ではないため対象から外す。
const formValueObjectNames = 'form|data|filters|filter|search|query|params|values|input'
const statusComparisonRestrictions = [
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][left.type='MemberExpression'][left.computed=false][left.property.name=/^(${businessCodeProperties})$/]:not([left.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][right.type='MemberExpression'][right.computed=false][right.property.name=/^(${businessCodeProperties})$/]:not([right.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][left.type='MemberExpression'][left.computed=true][left.property.value=/^(${businessCodeProperties})$/]:not([left.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
  {
    selector: `BinaryExpression[operator=/^(===|!==)$/][right.type='MemberExpression'][right.computed=true][right.property.value=/^(${businessCodeProperties})$/]:not([right.object.name=/^(${formValueObjectNames})$/])`,
    message: statusComparisonMessage,
  },
  {
    // 表示ラベル（日本語）の比較で色や挙動を決めない。色はサーバーが渡す
    selector: `BinaryExpression[operator=/^(===|!==)$/]:matches([left.type='Literal'][left.value=/^(危険物|割れ物)$/], [right.type='Literal'][right.value=/^(危険物|割れ物)$/])`,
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
