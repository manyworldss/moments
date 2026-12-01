import { useEffect, useState } from 'react'

/**
 * The arrival: the first time you open a moment each day, a departure board
 * flips to the city and the year, then the moment builds itself in. Tap to
 * skip. With reduced motion it never plays.
 *
 *   board  the board is up, the screen behind it waits
 *   enter  the board has gone, the screen animates in
 *   done   everything shown as normal (after a skip, or a repeat visit)
 */

export type ArrivalPhase = 'board' | 'enter' | 'done'

const ARRIVED = 'moments.arrived'
const BOARD_MS = 1700
const ENTER_MS = 3200

function dayKey(d = new Date()) {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

function readArrived(): Record<string, string> {
  try {
    return JSON.parse(localStorage.getItem(ARRIVED) ?? '{}')
  } catch {
    return {}
  }
}

function shouldArrive(id: string) {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return false
  // `?arrive` replays it every time, for trying the design.
  if (new URLSearchParams(window.location.search).has('arrive')) return true
  return readArrived()[id] !== dayKey()
}

function markArrived(id: string) {
  try {
    localStorage.setItem(ARRIVED, JSON.stringify({ ...readArrived(), [id]: dayKey() }))
  } catch {
    // Private mode: it plays again next time, nothing else breaks.
  }
}

export function useArrival(id: string) {
  const [phase, setPhase] = useState<ArrivalPhase>(() => (shouldArrive(id) ? 'board' : 'done'))

  useEffect(() => {
    if (phase === 'done') return
    if (phase === 'board') markArrived(id)
    const t = setTimeout(() => setPhase(phase === 'board' ? 'enter' : 'done'), phase === 'board' ? BOARD_MS : ENTER_MS)
    return () => clearTimeout(t)
  }, [phase, id])

  return { phase, skip: () => setPhase('done') }
}
