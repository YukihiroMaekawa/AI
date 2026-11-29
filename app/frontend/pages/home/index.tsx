import { Head } from '@inertiajs/react'

export default function Home({
  message,
  description,
}: {
  message: string
  description: string
}) {
  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-slate-50 px-4">
      <Head title="Hello World" />
      <h1 className="text-5xl font-bold tracking-tight text-slate-900">{message}</h1>
      <p className="mt-4 text-center text-base text-slate-600">{description}</p>
    </div>
  )
}
