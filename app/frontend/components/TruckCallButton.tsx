import { useEffect, useRef, useState } from 'react'
import { Button, Text } from '@mantine/core'
import { Device, type Call } from '@twilio/voice-sdk'

export default function TruckCallButton({
  truckId,
  terminalId,
  enabled,
}: {
  truckId: number
  terminalId: number | null
  enabled: boolean
}) {
  const [status, setStatus] = useState('')
  const [calling, setCalling] = useState(false)
  const callRef = useRef<Call | null>(null)
  const deviceRef = useRef<Device | null>(null)

  useEffect(
    () => () => {
      callRef.current?.disconnect()
      deviceRef.current?.destroy()
    },
    [],
  )

  const call = async () => {
    setStatus('')
    setCalling(true)
    try {
      const csrfToken = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
      const response = await fetch(`/trucks/${truckId}/voice_token`, {
        method: 'POST',
        headers: { Accept: 'application/json', 'X-CSRF-Token': csrfToken || '' },
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error || '通話トークンを取得できませんでした')

      const device = new Device(result.token)
      deviceRef.current = device
      const activeCall = await device.connect({ params: { To: result.identity } })
      callRef.current = activeCall
      activeCall.on('accept', () => setStatus('通話中'))
      activeCall.on('disconnect', finishCall)
      activeCall.on('error', () => {
        setStatus('通話に失敗しました')
        finishCall()
      })
      setStatus('発信中')
    } catch (error) {
      setStatus(error instanceof Error ? error.message : '通話を開始できませんでした')
      setCalling(false)
      deviceRef.current?.destroy()
      deviceRef.current = null
    }
  }

  const finishCall = () => {
    callRef.current = null
    deviceRef.current?.destroy()
    deviceRef.current = null
    setCalling(false)
    setStatus('通話終了')
  }

  return (
    <>
      <Button
        size="xs"
        variant="subtle"
        disabled={!enabled || !terminalId || calling}
        onClick={call}
        aria-label={`トラック ${truckId} に通話`}
      >
        {enabled && terminalId ? '通話' : '通話不可'}
      </Button>
      {calling ? (
        <Button
          size="xs"
          color="red"
          variant="subtle"
          onClick={() => callRef.current?.disconnect()}
        >
          通話終了
        </Button>
      ) : null}
      {status ? (
        <Text size="xs" role="status">
          {status}
        </Text>
      ) : null}
    </>
  )
}
