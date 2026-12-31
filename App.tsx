import { reloadAppAsync } from 'expo'
import { Button, View } from 'react-native'
import { getColors } from 'react-native-image-colors'

const url = 'http://127.0.0.1:48763/slow.png'

export function fetchAndReload() {
  void getColors(url, { cache: false }).catch(console.warn)
  setTimeout(() => void reloadAppAsync(), 300)
}

export default function App() {
  return (
    <View style={{ flex: 1, justifyContent: 'center' }}>
      <Button title="Fetch and reload" onPress={fetchAndReload} />
    </View>
  )
}
