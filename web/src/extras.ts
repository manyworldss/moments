import weeksData from '../../data/weeks.json'
import { cityName, dayPick, daysSinceStart, getMoment, schedule, yearOf, type Moment } from './data'

// ── Today: the daily pick, themed weeks, and on this day ───

export type Week = { id: string; title: string; start: string; days: number; intro: string; moments: Moment[] }

type WeekData = Omit<Week, 'moments'> & { moments: string[] }
const weeks: Week[] = (weeksData as WeekData[]).map((w) => ({
  ...w,
  moments: w.moments.map(getMoment).filter((m): m is Moment => !!m),
}))

const dayIndex = (iso: string, today: Date) => {
  const [y, mo, d] = iso.split('-').map(Number)
  return Math.floor((Date.UTC(today.getFullYear(), today.getMonth(), today.getDate()) - Date.UTC(y, mo - 1, d)) / 86_400_000)
}

/** The themed week running today, if there is one. */
export function weekOf(today: Date): Week | undefined {
  return weeks.find((w) => {
    const i = dayIndex(w.start, today)
    return i >= 0 && i < w.days && w.moments.length > 0
  })
}

/** Which day of the week's run today is (0 on its first day). */
export const weekDay = (w: Week, today: Date) => dayIndex(w.start, today)

/** The date a week's nth moment first comes up. */
export function weekDate(w: Week, n: number): Date {
  const [y, mo, d] = w.start.split('-').map(Number)
  return new Date(y, mo - 1, d + n, 12)
}

/** Today's moment for everyone: from the themed week when one is running, otherwise the rotation. */
export function todaysMoment(today: Date): Moment {
  const w = weekOf(today)
  return w ? w.moments[dayIndex(w.start, today) % w.moments.length] : dayPick(schedule, today)
}

/** "Moments #5": the day's number, counted from the rotation's start. */
export const dayNumber = (today: Date) => daysSinceStart(today) + 1

/** Sport and music moments whose date falls on today's month and day. */
export function onThisDay(today: Date): (Moment & { date: string })[] {
  const md = `${String(today.getMonth() + 1).padStart(2, '0')}-${String(today.getDate()).padStart(2, '0')}`
  return schedule.filter((m): m is Moment & { date: string } => m.kind !== 'film' && m.date.slice(5) === md)
}

// ── Related: around the same time, and nearby ──────────────

function km([a, b]: [number, number], [c, d]: [number, number]) {
  const r = Math.PI / 180
  const h = Math.sin(((c - a) * r) / 2) ** 2 + Math.cos(a * r) * Math.cos(c * r) * Math.sin(((d - b) * r) / 2) ** 2
  return 12742 * Math.asin(Math.sqrt(h))
}

export type Related = { m: Moment; note: string }

export function aroundTheSameTime(m: Moment, n = 2): Related[] {
  const y = yearOf(m)
  return schedule
    .filter((o) => o.id !== m.id)
    .map((o) => ({ o, d: yearOf(o) - y }))
    .filter(({ d }) => Math.abs(d) <= 10)
    .sort((a, b) => Math.abs(a.d) - Math.abs(b.d) || a.d - b.d)
    .slice(0, n)
    .map(({ o, d }) => ({
      m: o,
      note: d === 0 ? 'Same year' : `${Math.abs(d)} ${Math.abs(d) === 1 ? 'year' : 'years'} ${d > 0 ? 'later' : 'earlier'}`,
    }))
}

export function nearby(m: Moment, n = 2): Related[] {
  const here = m.primary_location.coordinates
  return schedule
    .filter((o) => o.id !== m.id)
    .map((o) => ({ o, d: km(here, o.primary_location.coordinates) }))
    // Only what's really nearby; a far-off "nearest" is just confusing.
    .filter(({ d }) => d <= 1500)
    .sort((a, b) => a.d - b.d)
    .slice(0, n)
    .map(({ o, d }) => ({
      m: o,
      note:
        cityName(o.primary_location) === cityName(m.primary_location)
          ? 'Same city'
          : d < 1000
            ? `${Math.round(d / 10) * 10} km away`
            : `${(Math.round(d / 100) * 100).toLocaleString('en-GB')} km away`,
    }))
}

// ── Guess the moment ───────────────────────────────────────

/** A small seeded random, so everyone gets the same options on the same day. */
function seeded(seed: number) {
  let s = seed >>> 0 || 1
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0
    return s / 2 ** 32
  }
}

export const placeName = (m: Moment) => cityName(m.primary_location) || m.primary_location.country

/** Six places to choose from, one of them right, the same for everyone today. */
export function guessOptions(answer: Moment, today: Date): string[] {
  const rnd = seeded(daysSinceStart(today) * 7919 + 17)
  const right = placeName(answer)
  const pool = [...new Set(schedule.map(placeName))].filter((p) => p !== right)
  for (let i = pool.length - 1; i > 0; i--) {
    const j = Math.floor(rnd() * (i + 1))
    ;[pool[i], pool[j]] = [pool[j], pool[i]]
  }
  const options = [right, ...pool.slice(0, 5)]
  for (let i = options.length - 1; i > 0; i--) {
    const j = Math.floor(rnd() * (i + 1))
    ;[options[i], options[j]] = [options[j], options[i]]
  }
  return options
}

export const MAX_TRIES = 3

const GUESSES = 'moments.guesses'
export type GuessRecord = { id: string; tries: string[]; solved: boolean }

function readGuesses(): Record<string, GuessRecord> {
  try {
    return JSON.parse(localStorage.getItem(GUESSES) ?? '{}')
  } catch {
    return {}
  }
}

export function readGuess(day: number): GuessRecord | undefined {
  return readGuesses()[day]
}

export function saveGuess(day: number, rec: GuessRecord) {
  try {
    localStorage.setItem(GUESSES, JSON.stringify({ ...readGuesses(), [day]: rec }))
  } catch {
    // Private mode: the result lasts until the page closes.
  }
}

/** The text people share: no spoilers, just how it went. */
export function shareText(day: number, rec: GuessRecord) {
  const squares = rec.tries.map((_, i) => (rec.solved && i === rec.tries.length - 1 ? '🟥' : '⬛')).join('')
  const line = rec.solved ? `got it in ${rec.tries.length}` : 'didn’t get it'
  return `Moments #${day} ${squares} ${line}\n${window.location.origin}`
}
