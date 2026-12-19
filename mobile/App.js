import { useEffect, useState } from 'react'
import {
  ActivityIndicator,
  Button,
  KeyboardAvoidingView,
  Platform,
  SafeAreaView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native'
import * as SecureStore from 'expo-secure-store'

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
        if (active) setSession(currentSession)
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
          <View style={styles.card}>
            <Text style={styles.title}>ログイン中</Text>
            <Text style={styles.label}>ドライバー</Text>
            <Text style={styles.value}>{session.driver.name}</Text>
            <Text style={styles.label}>車両</Text>
            <Text style={styles.value}>{session.truck.vehicle_number}</Text>
            <Text style={styles.expiry}>
              有効期限: {new Date(session.expires_at).toLocaleString()}
            </Text>
          </View>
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
  expiry: { marginTop: 16, fontSize: 14, color: '#667085' },
})
