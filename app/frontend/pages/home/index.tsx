import { Head } from '@inertiajs/react'
import HomeView, { HomeStats } from './indexView'

// コンテナコンポーネント: props の受け渡しを担当し、描画は View に委ねる
export default function Home({ stats }: { stats: HomeStats }) {
  return (
    <>
      <Head title="倉庫管理システム" />
      <HomeView stats={stats} />
    </>
  )
}
