import { useEffect, useRef, useState } from 'react'

type BarcodeDetectorConstructor = new (o: object) => {
  detect: (v: HTMLVideoElement) => Promise<{ rawValue: string }[]>
}

// QRコードのカメラ読み取りを担当するフック。
// BarcodeDetector 対応ブラウザでのみ動作し、未対応・起動失敗時は onError で
// 通知する（呼び出し側は手入力フォールバックへ誘導する）。
// 読み取り対象（target）は呼び出し側が決め、検出した値は onDetect で受け取る。
export function useQrScanner<T extends string>(onError: (message: string) => void) {
  const videoRef = useRef<HTMLVideoElement>(null)
  const streamRef = useRef<MediaStream | null>(null)
  const [scanning, setScanning] = useState<T | null>(null)

  const stop = () => {
    streamRef.current?.getTracks().forEach((t) => t.stop())
    streamRef.current = null
    setScanning(null)
  }

  const start = async (target: T, onDetect: (value: string) => void) => {
    // BarcodeDetector は対応ブラウザのみ。未対応の場合は手入力を使う。
    const Detector = (window as unknown as { BarcodeDetector?: BarcodeDetectorConstructor })
      .BarcodeDetector
    if (!Detector || !navigator.mediaDevices?.getUserMedia) {
      onError('このブラウザはカメラ読み取りに対応していません。コードを手入力してください。')
      return
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment' },
      })
      streamRef.current = stream
      setScanning(target)
      if (videoRef.current) {
        videoRef.current.srcObject = stream
        await videoRef.current.play()
      }
      const detector = new Detector({ formats: ['qr_code'] })
      const tick = async () => {
        if (!streamRef.current || !videoRef.current) return
        try {
          const codes = await detector.detect(videoRef.current)
          if (codes.length > 0) {
            const value = codes[0].rawValue
            stop()
            onDetect(value)
            return
          }
        } catch {
          // 読み取り失敗は無視して続行
        }
        setTimeout(() => void tick(), 400)
      }
      void tick()
    } catch {
      onError('カメラを起動できませんでした。コードを手入力してください。')
      setScanning(null)
    }
  }

  // 画面を離れるときはカメラを止める
  useEffect(() => {
    return () => {
      streamRef.current?.getTracks().forEach((t) => t.stop())
      streamRef.current = null
    }
  }, [])

  return { videoRef, scanning, start, stop }
}
