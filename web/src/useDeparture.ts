import { useEffect, useState } from 'react'

/**
 * Today's departure: on the first open of each day, a short greeting before
 * Today builds itself in. Tap to skip. Never with reduced motion, and not
 * again the same day.
 *
 *   greet  the greeting is up, Today waits behind it
 *   enter  the greeting has gone, Today's sections rise in one by one
 *   done   Today as normal
 */
export type DeparturePhase = 'greet' | 'enter' | 'done'

const OPENED = 'moments.opened'
const GREET_MS = 3000
const ENTER_MS = 1600

const dayKey = (d: Date) =>
  `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`

function shouldGreet(today: Date) {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return false
  // `?depart` plays it every time, for trying the design.
  if (new URLSearchParams(window.location.search).has('depart')) return true
  try {
    return localStorage.getItem(OPENED) !== dayKey(today)
  } catch {
    return false
  }
}

export function useDeparture(today: Date) {
  const [phase, setPhase] = useState<DeparturePhase>(() => (shouldGreet(today) ? 'greet' : 'done'))
  useEffect(() => {
    if (phase === 'done') return
    if (phase === 'greet') {
      try {
        localStorage.setItem(OPENED, dayKey(today))
      } catch {
        // Private mode: it greets again next time.
      }
    }
    const t = setTimeout(() => setPhase(phase === 'greet' ? 'enter' : 'done'), phase === 'greet' ? GREET_MS : ENTER_MS)
    return () => clearTimeout(t)
  }, [phase, today])
  return { phase, skip: () => setPhase(phase === 'greet' ? 'enter' : 'done') }
}

