import { useState, type CSSProperties } from 'react'
import { readPassport, titleOf } from './data'
import { dayNumber, MAX_TRIES, onThisDay, readGuess } from './extras'

function greeting(d: Date) {
  const h = d.getHours()
  if (h < 5) return 'Still up?'
  if (h < 12) return 'Good morning.'
  if (h < 18) return 'Good afternoon.'
  return 'Good evening.'
}

const words = ['', 'one', 'two', 'three']

/** One line, from what this device knows, most specific first. */
function personalLine(today: Date): string {
  const yesterday = readGuess(dayNumber(today) - 1)
  if (yesterday && (yesterday.solved || yesterday.tries.length >= MAX_TRIES)) {
    return yesterday.solved
      ? `Yesterday you got the guess in ${words[yesterday.tries.length]}.`
      : 'Yesterday’s guess got away. Today’s is new.'
  }
  const anniversary = onThisDay(today)[0]
  if (anniversary) {
    const years = today.getFullYear() - Number(anniversary.date.slice(0, 4))
    return `${years} years ago today: ${titleOf(anniversary)}.`
  }
  const places = Object.keys(readPassport()).length
  if (places === 0) return 'Your first trip starts here.'
  if (places === 1) return 'You’ve been to one place so far.'
  return `You’ve been to ${places} places so far.`
}

/** The greeting: the date, the day's number and one line from what this device already knows. */
export function DepartureGreeting({ today, leaving, onSkip }: { today: Date; leaving: boolean; onSkip: () => void }) {
  const [line] = useState(() => personalLine(today))
  const date = today.toLocaleDateString('en-GB', { weekday: 'long', day: 'numeric', month: 'long' })
  const rows = [greeting(today), date, `Moments #${dayNumber(today)}`, line]
  return (
    <button
      type="button"
      className={`depart${leaving ? ' is-leaving' : ''}`}
      onClick={onSkip}
      tabIndex={leaving ? -1 : undefined}
      aria-label={`${rows.join(' ')} Tap to continue.`}
    >
      <span className="depart__rows" aria-hidden="true">
        {rows.map((r, i) => (
          <span key={i} className={`depart__row depart__row--${i}`} style={{ '--n': i } as CSSProperties}>
            {r}
          </span>
        ))}
      </span>
      <span className="depart__skip label" aria-hidden="true">
        Tap to continue
      </span>
    </button>
  )
}
