import { useSyncExternalStore } from 'react'

/**
 * A tiny hash router, so the phone's back gesture and shared links work on a
 * static host with no server routes.
 *
 *   #/today              the day's highlight and the two doors
 *   #/today/film         today's film moment (Another steps through films)
 *   #/today/sport        today's sport moment (and #/today/music)
 *   #/today/guess        today's guess: the map and the year, pick the place
 *   #/map                the world map
 *   #/map/<id>           the world map, zoomed to one moment
 *   #/<tab>/m/<id>       a moment opened from that tab
 *   #/passport           the moments this device has opened
 */

export type Tab = 'today' | 'map' | 'passport'

const subscribe = (fn: () => void) => {
  window.addEventListener('hashchange', fn)
  return () => window.removeEventListener('hashchange', fn)
}
const read = () => window.location.hash

export function useRoute(): string[] {
  const hash = useSyncExternalStore(subscribe, read)
  return hash.replace(/^#\/?/, '').split('/').filter(Boolean).map(decodeURIComponent)
}

// How many steps we've pushed in this visit, so Back never leaves the app.
let depth = 0
window.addEventListener('popstate', () => {
  depth = Math.max(0, depth - 1)
})

export function go(path: string) {
  if (read() === `#${path}`) return
  depth++
  window.location.hash = path
  window.scrollTo(0, 0)
}

export function back(fallback: string) {
  if (depth > 0) window.history.back()
  else window.location.replace(`#${fallback}`)
}
