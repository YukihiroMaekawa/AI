import { Head, router } from '@inertiajs/react'
import LocationsIndexView, { Location } from './indexView'
import { confirmAction } from '../../lib/confirm'

// コンテナコンポーネント: 通信（削除）を担当し、描画は View に委ねる
export default function LocationsIndex({ locations }: { locations: Location[] }) {
  const destroy = (location: Location) => {
    confirmAction(`ロケーション「${location.name}」を削除しますか？`, () =>
      router.delete(`/locations/${location.id}`),
    )
  }

  return (
    <>
      <Head title="ロケーションマスター" />
      <LocationsIndexView locations={locations} onDelete={destroy} />
    </>
  )
}
