import { useSyncExternalStore } from 'react'

/**
 * Saved moments (the heart), on this device only, newest first. No account:
 * on iOS this can later sync between someone's own devices through iCloud.
 */
const SAVED = 'moments.saved'
const CHANGED = 'moments:saved'

function read(): string[] {
  try {
    const v = JSON.parse(localStorage.getItem(SAVED) ?? '[]')
    return Array.isArray(v) ? v : []
  } catch {
    return []
  }
}

// useSyncExternalStore needs the same array back until something changes.
let cache = read()

function subscribe(onChange: () => void) {
  const update = () => {
    cache = read()
    onChange()
  }
  window.addEventListener(CHANGED, update)
  window.addEventListener('storage', update) // another tab
  return () => {
    window.removeEventListener(CHANGED, update)
    window.removeEventListener('storage', update)
  }
}

export function useSaved(): string[] {
  return useSyncExternalStore(subscribe, () => cache)
}

export function toggleSaved(id: string) {
  const list = read()
  const next = list.includes(id) ? list.filter((x) => x !== id) : [id, ...list]
  try {
    localStorage.setItem(SAVED, JSON.stringify(next))
  } catch {
    // Private mode: the heart lasts until the page closes.
  }
  cache = next
  window.dispatchEvent(new Event(CHANGED))
}
