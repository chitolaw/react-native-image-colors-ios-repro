import { registerRootComponent } from 'expo'
import App, { fetchAndReload } from './App'
import { getColors } from 'react-native-image-colors'

registerRootComponent(App)

// Optional device checks. Only the first runtime may start a test.
const base = 'http://127.0.0.1:48763'
async function runIfRequested() {
  const action = await (await fetch(base + '/boot')).text()
  if (action === 'test') fetchAndReload()
  if (action === 'control') {
    const result = await getColors(base + '/slow.png', { cache: false })
    if (result.background === '#FF0000') await fetch(base + '/red')
  }
}
setTimeout(() => runIfRequested().catch(console.warn), 400)
