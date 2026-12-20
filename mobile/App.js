import { useEffect, useRef, useState } from 'react'
import {
  ActivityIndicator,
  Button,
  KeyboardAvoidingView,
  Platform,
  Pressable,
  SafeAreaView,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native'
import * as Location from 'expo-location'
import * as SecureStore from 'expo-secure-store'
import MapView, { Marker } from 'react-native-maps'
import { Call, Voice } from '@twilio/voice-react-native-sdk'

const API_URL = process.env.EXPO_PUBLIC_API_URL || 'http://10.0.2.2:3000'
const TERMINAL_CODE = process.env.EXPO_PUBLIC_TERMINAL_CODE || ''
const TOKEN_KEY = 'driver-session-token'

export default function App() {
  const [driverCode, setDriverCode] = useState('')
  const [password, setPassword] = useState('')
  const [session, setSession] = useState(null)
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    let active = true
    const restoreSession = async () => {
      const token = await SecureStore.getItemAsync(TOKEN_KEY)
      if (!token) {
        if (active) setLoading(false)
        return
      }

      try {
        const response = await fetch(`${API_URL}/api/v1/driver_session`, {
          headers: { Authorization: ['Bearer', token].join(' ') },
        })
        if (!response.ok) throw new Error('ログインの有効期限が切れました')
        const currentSession = await response.json()
        if (active) setSession({ ...currentSession, token })
      } catch {
        await SecureStore.deleteItemAsync(TOKEN_KEY)
      } finally {
        if (active) setLoading(false)
      }
    }
    restoreSession()
    return () => {
      active = false
    }
  }, [])

  const login = async () => {
    setError('')
    if (!TERMINAL_CODE) {
      setError('端末IDが設定されていません。管理者にお問い合わせください')
      return
    }
    setLoading(true)
    try {
      const response = await fetch(`${API_URL}/api/v1/driver_sessions`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          terminal_code: TERMINAL_CODE,
          driver_code: driverCode,
          password,
        }),
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.errors?.[0] || 'ログインできませんでした')
      await SecureStore.setItemAsync(TOKEN_KEY, result.token)
      setSession(result)
      setPassword('')
    } catch (loginError) {
      setError(loginError.message || 'サーバーに接続できませんでした')
    } finally {
      setLoading(false)
    }
  }

  return (
    <SafeAreaView style={styles.safeArea}>
      <KeyboardAvoidingView
        style={styles.container}
        behavior={Platform.OS === 'ios' ? 'padding' : undefined}
      >
        {loading ? (
          <ActivityIndicator size="large" />
        ) : session ? (
          <DriverMessages session={session} />
        ) : (
          <View style={styles.card}>
            <Text style={styles.title}>車両端末ログイン</Text>
            <Text style={styles.label}>ドライバーID</Text>
            <TextInput
              style={styles.input}
              value={driverCode}
              onChangeText={setDriverCode}
              autoCapitalize="none"
              autoCorrect={false}
              accessibilityLabel="ドライバーID"
            />
            <Text style={styles.label}>6桁パスワード</Text>
            <TextInput
              style={styles.input}
              value={password}
              onChangeText={setPassword}
              keyboardType="number-pad"
              maxLength={6}
              secureTextEntry
              accessibilityLabel="6桁パスワード"
            />
            {error ? <Text style={styles.error}>{error}</Text> : null}
            <Button
              title="ログイン"
              onPress={login}
              disabled={loading}
            />
          </View>
        )}
      </KeyboardAvoidingView>
    </SafeAreaView>
  )
}

function DriverMessages({ session }) {
  const [messages, setMessages] = useState([])
  const [templates, setTemplates] = useState([])
  const [stopped, setStopped] = useState(Boolean(session.stopped))
  const [content, setContent] = useState('')
  const [error, setError] = useState('')
  const [saving, setSaving] = useState(false)
  const [incomingCall, setIncomingCall] = useState(null)
  const [activeCall, setActiveCall] = useState(null)
  const [callError, setCallError] = useState('')

  useEffect(() => {
    let active = true
    let voice
    let token

    const registerForCalls = async () => {
      try {
        const response = await fetch(`${API_URL}/api/v1/driver_session/voice_token`, {
          headers: { Authorization: ['Bearer', session.token].join(' ') },
        })
        const result = await response.json()
        if (!response.ok) throw new Error(result.errors?.[0] || '通話を利用できません')
        if (!active) return

        token = result.token
        voice = new Voice()
        voice.on(Voice.Event.CallInvite, (invite) => setIncomingCall(invite))
        voice.on(Voice.Event.Error, () => setCallError('通話の接続に失敗しました'))
        await voice.register(token)
      } catch (voiceError) {
        if (active) setCallError(voiceError.message || '通話を利用できません')
      }
    }

    registerForCalls()
    return () => {
      active = false
      voice?.removeAllListeners()
      if (voice && token) voice.unregister(token).catch(() => {})
    }
  }, [session.token])

  useEffect(() => {
    let active = true
    const headers = { Authorization: ['Bearer', session.token].join(' ') }
    let socket

    const loadMessages = async () => {
      try {
        const response = await fetch(`${API_URL}/api/v1/driver_messages`, { headers })
        if (!response.ok) throw new Error('メッセージを取得できませんでした')
        const result = await response.json()
        if (active) {
          setMessages(result.messages)
          setTemplates(result.templates)
          setStopped(result.stopped)
        }
      } catch (loadError) {
        if (active) setError(loadError.message)
      }
    }

    loadMessages()
    const cableUrl = `${API_URL.replace(/^http/, 'ws')}/cable`
    socket = new WebSocket(cableUrl, [
      'actioncable-v1-json',
      `driver-session.${session.token}`,
    ])
    socket.onopen = () => {
      socket.send(JSON.stringify({
        command: 'subscribe',
        identifier: JSON.stringify({
          channel: 'TruckMessagesChannel',
          vehicle_terminal_id: session.vehicle_terminal_id,
        }),
      }))
    }
    socket.onmessage = (event) => {
      try {
        const data = JSON.parse(event.data)
        const payload = data.message
        if (payload?.message) {
          setMessages((current) =>
            current.some((message) => message.id === payload.message.id)
              ? current
              : [...current, payload.message],
          )
        }
        if (typeof payload?.stopped === 'boolean') setStopped(payload.stopped)
      } catch {
        setError('リアルタイム接続の応答を読み取れませんでした')
      }
    }
    socket.onerror = () => {
      if (active) setError('リアルタイム接続に失敗しました。更新して再接続してください')
    }

    return () => {
      active = false
      socket?.close()
    }
  }, [session.token, session.vehicle_terminal_id])

  const send = async (message) => {
    setError('')
    setSaving(true)
    try {
      const response = await fetch(`${API_URL}/api/v1/driver_messages`, {
        method: 'POST',
        headers: {
          Authorization: ['Bearer', session.token].join(' '),
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(message),
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.errors?.[0] || '送信できませんでした')
      setMessages((current) =>
        current.some((item) => item.id === result.message.id)
          ? current
          : [...current, result.message],
      )
      setContent('')
    } catch (sendError) {
      setError(sendError.message)
    } finally {
      setSaving(false)
    }
  }

  const updateStatus = async (nextStopped) => {
    setError('')
    setSaving(true)
    try {
      const response = await fetch(`${API_URL}/api/v1/driver_session/status`, {
        method: 'PATCH',
        headers: {
          Authorization: ['Bearer', session.token].join(' '),
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ stopped: nextStopped }),
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.errors?.[0] || '状態を更新できませんでした')
      setStopped(result.stopped)
    } catch (statusError) {
      setError(statusError.message)
    } finally {
      setSaving(false)
    }
  }

  const acceptCall = async () => {
    setCallError('')
    try {
      const call = await incomingCall.accept()
      setIncomingCall(null)
      setActiveCall(call)
      call.on(Call.Event.Disconnected, () => setActiveCall(null))
      call.on(Call.Event.ConnectFailure, () => {
        setActiveCall(null)
        setCallError('通話に接続できませんでした')
      })
    } catch {
      setCallError('通話に応答できませんでした')
      setIncomingCall(null)
    }
  }

  const rejectCall = async () => {
    try {
      await incomingCall.reject()
      setIncomingCall(null)
    } catch {
      setCallError('着信を拒否できませんでした')
    }
  }

  return (
    <ScrollView contentContainerStyle={styles.messageScreen}>
      <View style={styles.card}>
        <Text style={styles.title}>車両端末メッセージ</Text>
        <Text style={styles.value}>{session.driver.name} / {session.truck.vehicle_number}</Text>
        <DriverWorkManagement session={session} onStoppedChange={setStopped} />
        <DriverDeliveryRoute session={session} />
        {incomingCall ? (
          <View style={styles.callPanel}>
            <Text style={styles.callTitle}>管理者から着信中</Text>
            <Text style={styles.value}>{incomingCall.getFrom()}</Text>
            <Pressable
              style={[styles.callButton, styles.acceptButton]}
              onPress={acceptCall}
              accessibilityRole="button"
            >
              <Text style={styles.callButtonText}>通話に応答</Text>
            </Pressable>
            <Pressable
              style={[styles.callButton, styles.rejectButton]}
              onPress={rejectCall}
              accessibilityRole="button"
            >
              <Text style={styles.callButtonText}>拒否</Text>
            </Pressable>
          </View>
        ) : null}
        {activeCall ? (
          <View style={styles.callPanel}>
            <Text style={styles.callTitle}>通話中</Text>
            <Pressable
              style={[styles.callButton, styles.rejectButton]}
              onPress={() => activeCall.disconnect()}
              accessibilityRole="button"
            >
              <Text style={styles.callButtonText}>通話終了</Text>
            </Pressable>
          </View>
        ) : null}
        {callError ? <Text style={styles.error}>{callError}</Text> : null}
        <Text style={styles.label}>{stopped ? '停止中' : '走行中'}</Text>
        <Button
          title={stopped ? '走行中として更新' : '停止中として更新'}
          onPress={() => updateStatus(!stopped)}
          disabled={saving}
        />
        <Text style={styles.label}>管理者とのメッセージ</Text>
        <View style={styles.messageList}>
          {messages.map((message) => (
            <View key={message.id} style={styles.message}>
              <Text style={styles.label}>{message.sender_name}</Text>
              <Text style={styles.value}>{message.content}</Text>
            </View>
          ))}
          {messages.length === 0 && <Text style={styles.expiry}>メッセージはありません</Text>}
        </View>
        <Text style={styles.label}>返信の定型文</Text>
        {templates.map((template) => (
          <Button
            key={template.id}
            title={template.content}
            onPress={() => send({ template_id: template.id })}
            disabled={saving}
          />
        ))}
        <Text style={styles.label}>フリーテキスト（停止中のみ）</Text>
        <TextInput
          style={[styles.input, !stopped && styles.disabledInput]}
          value={content}
          onChangeText={setContent}
          editable={stopped && !saving}
          accessibilityLabel="メッセージ"
          multiline
        />
        <Button
          title="送信"
          onPress={() => send({ content })}
          disabled={!stopped || !content.trim() || saving}
        />
        {error ? <Text style={styles.error}>{error}</Text> : null}
        <Text style={styles.expiry}>
          有効期限: {new Date(session.expires_at).toLocaleString()}
        </Text>
      </View>
    </ScrollView>
  )
}

function DriverWorkManagement({ session, onStoppedChange }) {
  const [status, setStatus] = useState(null)
  const [items, setItems] = useState([])
  const [results, setResults] = useState({})
  const [error, setError] = useState('')
  const [saving, setSaving] = useState(false)

  const headers = {
    Authorization: ['Bearer', session.token].join(' '),
    'Content-Type': 'application/json',
  }

  const loadStatus = async () => {
    try {
      const response = await fetch(`${API_URL}/api/v1/driver_session/work_session`, { headers })
      const result = await response.json()
      if (!response.ok) throw new Error(result.errors?.[0] || '勤務状況を取得できませんでした')
      setStatus(result)
      onStoppedChange(result.stopped)
      if (result.work_session?.inspection) {
        setResults(Object.fromEntries(result.work_session.inspection.map((item) => [
          item.item_id,
          { passed: item.passed, note: item.note || '' },
        ])))
      }
    } catch (loadError) {
      setError(loadError.message)
    }
  }

  useEffect(() => {
    let active = true
    const refresh = async () => {
      if (!active) return
      await loadStatus()
    }
    const loadInspectionItems = async () => {
      try {
        const response = await fetch(
          `${API_URL}/api/v1/driver_session/work_session/inspection_items`,
          { headers },
        )
        const result = await response.json()
        if (!response.ok) throw new Error(result.errors?.[0] || '点検項目を取得できませんでした')
        if (active) setItems(result.items)
      } catch (loadError) {
        if (active) setError(loadError.message)
      }
    }

    refresh()
    loadInspectionItems()
    const interval = setInterval(refresh, 60000)
    return () => {
      active = false
      clearInterval(interval)
    }
  }, [session.token])

  const submit = async (path, body = undefined) => {
    setError('')
    setSaving(true)
    try {
      const response = await fetch(`${API_URL}/api/v1/driver_session/work_session/${path}`, {
        method: 'POST',
        headers,
        body: body ? JSON.stringify(body) : undefined,
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.errors?.[0] || '勤務状況を更新できませんでした')
      if (result.state) {
        setStatus(result)
        onStoppedChange(result.stopped)
      } else {
        await loadStatus()
      }
    } catch (submitError) {
      setError(submitError.message)
    } finally {
      setSaving(false)
    }
  }

  const currentWork = status?.work_session
  const needsInspection = currentWork && !currentWork.inspection

  return (
    <View style={styles.workSection}>
      <Text style={styles.label}>勤務管理</Text>
      {status?.continuous_driving_warning ? (
        <Text style={styles.warning}>
          連続運転が4時間に達しました。休憩を取ってください。
        </Text>
      ) : null}
      {!currentWork ? (
        <Button
          title="勤務開始"
          onPress={() => submit('start')}
          disabled={saving || status?.state !== 'not_started'}
        />
      ) : (
        <>
          <Text style={styles.value}>
            {status.state === 'on_break' ? '休憩中' : '勤務中'}
          </Text>
          <Text style={styles.label}>
            勤務時間: {Math.floor(currentWork.working_seconds / 3600)}時間
            {Math.floor((currentWork.working_seconds % 3600) / 60)}分
          </Text>
          {needsInspection ? (
            <View style={styles.checklist}>
              <Text style={styles.label}>出発前車両点検</Text>
              {items.map((item) => {
                const result = results[item.id] || {}
                return (
                  <View key={item.id} style={styles.checkItem}>
                    <Text style={styles.value}>{item.name}</Text>
                    <Button
                      title={result.passed === true ? '✓ 良好' : '良好'}
                      onPress={() => setResults((current) => ({
                        ...current,
                        [item.id]: { ...current[item.id], passed: true },
                      }))}
                    />
                    <Button
                      title={result.passed === false ? '要確認 ✓' : '要確認'}
                      color="#b42318"
                      onPress={() => setResults((current) => ({
                        ...current,
                        [item.id]: { ...current[item.id], passed: false },
                      }))}
                    />
                    {result.passed === false ? (
                      <TextInput
                        style={styles.input}
                        value={result.note || ''}
                        onChangeText={(note) => setResults((current) => ({
                          ...current,
                          [item.id]: { ...current[item.id], note },
                        }))}
                        placeholder="確認事項（任意）"
                      />
                    ) : null}
                  </View>
                )
              })}
              <Button
                title="点検結果を登録"
                onPress={() => submit('inspection', {
                  results: items.map((item) => ({
                    item_id: item.id,
                    ...results[item.id],
                  })),
                })}
                disabled={saving || items.length === 0 || items.some((item) =>
                  typeof results[item.id]?.passed !== 'boolean')}
              />
            </View>
          ) : null}
          <Button
            title={status.state === 'on_break' ? '休憩終了' : '休憩開始'}
            onPress={() => submit(status.state === 'on_break' ? 'break/end' : 'break/start')}
            disabled={saving || status.state === 'not_started'}
          />
          {status.state !== 'on_break' ? (
            <Button title="勤務終了" onPress={() => submit('end')} disabled={saving} />
          ) : null}
        </>
      )}
      {error ? <Text style={styles.error}>{error}</Text> : null}
    </View>
  )
}

function DriverDeliveryRoute({ session }) {
  const [deliveries, setDeliveries] = useState([])
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    let active = true
    const loadDeliveries = async () => {
      try {
        const response = await fetch(`${API_URL}/api/v1/driver_session/deliveries`, {
          headers: { Authorization: ['Bearer', session.token].join(' ') },
        })
        const result = await response.json()
        if (!response.ok) throw new Error(result.errors?.[0] || '配送先を取得できませんでした')
        if (active) setDeliveries(result.deliveries)
      } catch (loadError) {
        if (active) setError(loadError.message)
      } finally {
        if (active) setLoading(false)
      }
    }

    loadDeliveries()
    return () => {
      active = false
    }
  }, [session.token])

  const completeDelivery = async (visitOrder) => {
    setError('')
    setSaving(true)
    try {
      const response = await fetch(
        `${API_URL}/api/v1/driver_session/deliveries/${visitOrder}/complete`,
        {
          method: 'PATCH',
          headers: { Authorization: ['Bearer', session.token].join(' ') },
        },
      )
      const result = await response.json()
      if (!response.ok) throw new Error(result.errors?.[0] || '配送完了を更新できませんでした')
      setDeliveries(result.deliveries)
    } catch (completeError) {
      setError(completeError.message)
    } finally {
      setSaving(false)
    }
  }

  const nextStop = deliveries.find((delivery) => !delivery.completed)

  return (
    <View style={styles.deliverySection}>
      <Text style={styles.label}>今日の配送先</Text>
      <DriverLocationMap nextStop={nextStop} session={session} />
      {loading ? <ActivityIndicator /> : null}
      {!loading && deliveries.length === 0 ? (
        <Text style={styles.expiry}>今日の配送先はありません</Text>
      ) : null}
      {deliveries.map((delivery) => (
        <View
          key={delivery.visit_order}
          style={[
            styles.delivery,
            delivery.visit_order === nextStop?.visit_order && styles.nextDelivery,
            delivery.completed && styles.completedDelivery,
          ]}
        >
          <Text style={styles.deliveryTitle}>
            {delivery.completed ? '完了' : `訪問 ${delivery.visit_order}`}
            {delivery.visit_order === nextStop?.visit_order ? ' · 次の配送先' : ''}
          </Text>
          <Text style={styles.label}>{delivery.recipient_name}</Text>
          <Text style={styles.value}>{delivery.address}</Text>
          <Text style={styles.label}>箱数: {delivery.box_count}箱</Text>
          <Text style={styles.label}>配送希望時間: {delivery.delivery_time}</Text>
          {!delivery.completed && delivery.visit_order === nextStop?.visit_order ? (
            <Button
              title="配送完了"
              onPress={() => completeDelivery(delivery.visit_order)}
              disabled={saving}
            />
          ) : null}
        </View>
      ))}
      {error ? <Text style={styles.error}>{error}</Text> : null}
    </View>
  )
}

function DriverLocationMap({ nextStop, session }) {
  const [location, setLocation] = useState(null)
  const [permissionDenied, setPermissionDenied] = useState(false)
  const [error, setError] = useState('')
  const mapRef = useRef(null)
  const hasDestination = nextStop?.latitude != null && nextStop?.longitude != null

  useEffect(() => {
    let active = true
    let subscription
    const showCurrentLocation = async () => {
      try {
        const { status } = await Location.requestForegroundPermissionsAsync()
        if (status !== 'granted') {
          if (active) setPermissionDenied(true)
          return
        }

        const publishLocation = ({ latitude, longitude }) =>
          fetch(`${API_URL}/api/v1/driver_session/location`, {
            method: 'PATCH',
            headers: {
              Authorization: ['Bearer', session.token].join(' '),
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({ latitude, longitude }),
          }).catch(() => {})
        const currentLocation = await Location.getCurrentPositionAsync({})
        if (!active) return
        setLocation(currentLocation.coords)
        publishLocation(currentLocation.coords)
        subscription = await Location.watchPositionAsync(
          {
            accuracy: Location.Accuracy.Balanced,
            timeInterval: 10000,
            distanceInterval: 25,
          },
          (currentLocation) => {
            if (!active) return

            setLocation(currentLocation.coords)
            publishLocation(currentLocation.coords)
          },
        )
        if (!active) subscription.remove()
      } catch {
        if (!active) return
        setError('現在位置を取得できませんでした。端末の位置情報サービスを確認してください。')
      }
    }

    showCurrentLocation()
    return () => {
      active = false
      subscription?.remove()
    }
  }, [session.token])

  useEffect(() => {
    if (!location || !hasDestination) return

    mapRef.current?.fitToCoordinates(
      [
        { latitude: location.latitude, longitude: location.longitude },
        { latitude: nextStop.latitude, longitude: nextStop.longitude },
      ],
      { edgePadding: { top: 48, right: 48, bottom: 48, left: 48 }, animated: true },
    )
  }, [location, hasDestination, nextStop?.latitude, nextStop?.longitude])

  return (
    <View style={styles.mapSection}>
      <Text style={styles.label}>
        {nextStop ? `次の配送先: ${nextStop.recipient_name}` : '現在位置'}
      </Text>
      {permissionDenied ? (
        <Text style={styles.error}>
          位置情報の使用が許可されていません。端末の設定で許可してください。
        </Text>
      ) : null}
      {error ? <Text style={styles.error}>{error}</Text> : null}
      {!permissionDenied && !error && !location ? (
        <View style={styles.locationLoading}>
          <ActivityIndicator />
          <Text style={styles.expiry}>現在位置を取得中...</Text>
        </View>
      ) : null}
      {nextStop && !hasDestination ? (
        <Text style={styles.expiry}>次の配送先の地図位置は未登録です</Text>
      ) : null}
      {location ? (
        <MapView
          ref={mapRef}
          style={styles.map}
          initialRegion={{
            latitude: location.latitude,
            longitude: location.longitude,
            latitudeDelta: 0.01,
            longitudeDelta: 0.01,
          }}
          showsUserLocation
          showsMyLocationButton
        >
          {hasDestination ? (
            <Marker
              coordinate={{ latitude: nextStop.latitude, longitude: nextStop.longitude }}
              title={`次の配送先: ${nextStop?.recipient_name || ''}`}
              description={nextStop?.address}
            />
          ) : null}
        </MapView>
      ) : null}
    </View>
  )
}

const styles = StyleSheet.create({
  safeArea: { flex: 1, backgroundColor: '#f4f6f8' },
  container: { flex: 1, justifyContent: 'center', padding: 24 },
  card: { gap: 12, padding: 24, borderRadius: 12, backgroundColor: '#fff' },
  title: { marginBottom: 8, fontSize: 24, fontWeight: '700', color: '#182230' },
  label: { fontSize: 14, fontWeight: '600', color: '#344054' },
  value: { fontSize: 20, color: '#182230' },
  input: {
    minHeight: 48,
    paddingHorizontal: 12,
    borderWidth: 1,
    borderColor: '#d0d5dd',
    borderRadius: 8,
    fontSize: 18,
  },
  error: { color: '#b42318' },
  warning: {
    padding: 12,
    borderRadius: 8,
    backgroundColor: '#fef3f2',
    color: '#b42318',
    fontSize: 16,
    fontWeight: '700',
  },
  expiry: { marginTop: 16, fontSize: 14, color: '#667085' },
  messageScreen: { flexGrow: 1, justifyContent: 'center', padding: 24 },
  messageList: { gap: 8, maxHeight: 300 },
  message: { gap: 4, padding: 10, borderRadius: 8, backgroundColor: '#f4f6f8' },
  disabledInput: { backgroundColor: '#eaecf0' },
  callPanel: { gap: 12, padding: 16, borderRadius: 12, backgroundColor: '#eff8ff' },
  callTitle: { fontSize: 22, fontWeight: '700', color: '#182230', textAlign: 'center' },
  callButton: { minHeight: 64, justifyContent: 'center', borderRadius: 12, padding: 12 },
  acceptButton: { backgroundColor: '#039855' },
  rejectButton: { backgroundColor: '#d92d20' },
  callButtonText: { color: '#fff', fontSize: 20, fontWeight: '700', textAlign: 'center' },
  mapSection: { gap: 8 },
  map: { height: 280, borderRadius: 8 },
  locationLoading: { minHeight: 120, justifyContent: 'center', alignItems: 'center' },
  deliverySection: { gap: 8 },
  workSection: { gap: 8, padding: 12, borderRadius: 8, backgroundColor: '#f4f6f8' },
  checklist: { gap: 8, padding: 12, borderRadius: 8, backgroundColor: '#fff' },
  checkItem: { gap: 6, paddingVertical: 8, borderBottomWidth: 1, borderColor: '#eaecf0' },
  delivery: { gap: 6, padding: 12, borderRadius: 8, backgroundColor: '#f4f6f8' },
  nextDelivery: { borderWidth: 2, borderColor: '#1570ef' },
  completedDelivery: { opacity: 0.45 },
  deliveryTitle: { fontSize: 16, fontWeight: '700', color: '#182230' },
})
