const app = require('./app.json')

module.exports = ({ config }) => ({
  ...config,
  ...app.expo,
  plugins: [
    ...app.expo.plugins,
    [
      'expo-location',
      {
        locationWhenInUsePermission:
          '現在位置を地図に表示するため、位置情報へのアクセスを許可してください。',
      },
    ],
    ['react-native-maps', { androidGoogleMapsApiKey: process.env.GOOGLE_MAPS_API_KEY }],
  ],
})
