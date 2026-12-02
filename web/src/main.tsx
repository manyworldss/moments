import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import '@fontsource/inter/latin-400.css'
import '@fontsource/inter/latin-500.css'
import './index.css'
import App from './App.tsx'
import { applySavedTheme } from './theme'

applySavedTheme()

// From the home screen, pinch-zoom makes it feel like a web page; stop it there.
// In a normal browser tab it's left alone, since people may need to zoom.
const standalone =
  window.matchMedia('(display-mode: standalone)').matches ||
  (navigator as Navigator & { standalone?: boolean }).standalone === true
if (standalone) {
  for (const e of ['gesturestart', 'gesturechange']) document.addEventListener(e, (ev) => ev.preventDefault(), { passive: false })
  document.documentElement.classList.add('standalone')
}

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
)
