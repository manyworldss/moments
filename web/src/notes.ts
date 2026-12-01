import { useSyncExternalStore } from 'react'

/**
 * "Where were you?": private notes on moments, on this device only. Nothing
 * is sent anywhere. Browser storage can be cleared, so export comes before
 * anyone writes something they care about (see Future Ideas, Thoughtbook).
 */
const NOTES = 'moments.notes'
const CHANGED = 'moments:notes'
export type Note = { text: string; updated: string }

function read(): Record<string, Note> {
  try {
    const v = JSON.parse(localStorage.getItem(NOTES) ?? '{}')
    return v && typeof v === 'object' ? v : {}
  } catch {
    return {}
  }
}

let cache = read()

function subscribe(onChange: () => void) {
  const update = () => {
    cache = read()
    onChange()
  }
  window.addEventListener(CHANGED, update)
  window.addEventListener('storage', update)
  return () => {
    window.removeEventListener(CHANGED, update)
    window.removeEventListener('storage', update)
  }
}

export function useNotes(): Record<string, Note> {
  return useSyncExternalStore(subscribe, () => cache)
}

export function writeNote(id: string, text: string) {
  const all = read()
  if (text.trim()) all[id] = { text, updated: new Date().toISOString() }
  else delete all[id]
  try {
    localStorage.setItem(NOTES, JSON.stringify(all))
  } catch {
    // Private mode: the note lasts until the page closes.
  }
  cache = all
  window.dispatchEvent(new Event(CHANGED))
}
