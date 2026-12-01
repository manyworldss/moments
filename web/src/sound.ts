import { useSyncExternalStore } from 'react'

/**
 * Small UI sounds, made in the browser (no audio files, nothing licensed):
 * a soft click, a stamp, a right and a wrong. Phones only allow sound after a
 * tap, and every sound here follows one. Can be turned off in the passport.
 */
const KEY = 'moments.sound'
const CHANGED = 'moments:sound'
let ctx: AudioContext | null = null

const isOn = () => {
  try {
    return localStorage.getItem(KEY) !== 'off'
  } catch {
    return true
  }
}

export function useSoundOn() {
  return useSyncExternalStore(
    (fn) => {
      window.addEventListener(CHANGED, fn)
      return () => window.removeEventListener(CHANGED, fn)
    },
    isOn,
  )
}

export function setSound(on: boolean) {
  try {
    localStorage.setItem(KEY, on ? 'on' : 'off')
  } catch {
    // Private mode: the choice lasts until the page closes.
  }
  window.dispatchEvent(new Event(CHANGED))
}

function audio(): AudioContext | null {
  if (!isOn() || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return null
  try {
    ctx ??= new AudioContext()
    if (ctx.state === 'suspended') void ctx.resume()
    return ctx
  } catch {
    return null
  }
}

function tone(freq: number, ms: number, { type = 'sine' as OscillatorType, gain = 0.12, at = 0, slide = 0 } = {}) {
  const a = audio()
  if (!a) return
  const t = a.currentTime + at
  const o = a.createOscillator()
  const g = a.createGain()
  o.type = type
  o.frequency.setValueAtTime(freq, t)
  if (slide) o.frequency.exponentialRampToValueAtTime(freq * slide, t + ms / 1000)
  g.gain.setValueAtTime(gain, t)
  g.gain.exponentialRampToValueAtTime(0.0001, t + ms / 1000)
  o.connect(g).connect(a.destination)
  o.start(t)
  o.stop(t + ms / 1000 + 0.02)
}

function noise(ms: number, { gain = 0.08, at = 0, freq = 2400 } = {}) {
  const a = audio()
  if (!a) return
  const len = Math.floor((a.sampleRate * ms) / 1000)
  const buf = a.createBuffer(1, len, a.sampleRate)
  const d = buf.getChannelData(0)
  for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / len) ** 3
  const src = a.createBufferSource()
  src.buffer = buf
  const f = a.createBiquadFilter()
  f.type = 'bandpass'
  f.frequency.value = freq
  const g = a.createGain()
  g.gain.value = gain
  src.connect(f).connect(g).connect(a.destination)
  src.start(a.currentTime + at)
}

/** A short buzz where the browser allows it (Android; iPhones need the app). */
function buzz(pattern: number | number[]) {
  if (!isOn()) return
  try {
    navigator.vibrate?.(pattern)
  } catch {
    // Not supported: fine.
  }
}

export const sound = {
  /** A flap landing. */
  click: (at = 0) => noise(28, { at, gain: 0.07 }),
  /** A rubber stamp. */
  stamp: () => {
    buzz(18)
    tone(120, 160, { slide: 0.5, gain: 0.25 })
    noise(60, { gain: 0.1, freq: 900 })
  },
  right: () => {
    buzz([12, 60, 12])
    tone(660, 140, { type: 'triangle', gain: 0.1 })
    tone(990, 220, { type: 'triangle', gain: 0.1, at: 0.1 })
  },
  wrong: () => {
    buzz(40)
    tone(200, 220, { type: 'triangle', gain: 0.12, slide: 0.7 })
  },
}
