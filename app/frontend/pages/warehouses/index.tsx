import { Head, router } from '@inertiajs/react'
import WarehousesIndexView, { Warehouse } from './indexView'

// コンテナコンポーネント: 通信（削除）を担当し、描画は View に委ねる
export default function WarehousesIndex({ warehouses }: { warehouses: Warehouse[] }) {
  const destroy = (warehouse: Warehouse) => {
    if (window.confirm(`倉庫「${warehouse.name}」を削除しますか？`)) {
      router.delete(`/warehouses/${warehouse.id}`)
    }
  }

  return (
    <>
      <Head title="倉庫マスター" />
      <WarehousesIndexView warehouses={warehouses} onDelete={destroy} />
    </>
  )
}
