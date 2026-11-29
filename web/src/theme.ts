export const THEME = 'moments.theme'

/** Apply a light/dark choice saved on this device. Without one, the app follows the system. */
export function applySavedTheme() {
  try {
    const t = localStorage.getItem(THEME)
    if (t === 'light' || t === 'dark') document.documentElement.dataset.theme = t
  } catch {
    // Private mode: follow the system.
  }
}
