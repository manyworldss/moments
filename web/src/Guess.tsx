import { useState } from 'react'
import { CityMap, YearRoll } from './CityMap'
import { AppHeader, TabBar } from './components'
import { cityName, kindLabel, readPassport, yearOf } from './data'
import {
  dayNumber,
  guessOptions,
  MAX_TRIES,
  placeName,
  readGuess,
  saveGuess,
  shareText,
  todaysMoment,
  type GuessRecord,
} from './extras'
import { back, go } from './router'
import { sound } from './sound'

/**
 * Guess the moment: today's map with no names on it, and the year. Pick the
 * city from six. Each wrong guess gives a clue. Three tries, once a day, the
 * same for everyone, and a result you can share without spoiling it.
 */
export function Guess({ today }: { today: Date }) {
  const m = todaysMoment(today)
  const day = dayNumber(today)
  const options = guessOptions(m, today)
  const right = placeName(m)
  const [rec, setRec] = useState<GuessRecord>(() => readGuess(day) ?? { id: m.id, tries: [], solved: false })
  const [shared, setShared] = useState('')
  const over = rec.solved || rec.tries.length >= MAX_TRIES
  const wrong = rec.tries.filter((t) => t !== right).length

  const pick = (p: string) => {
    if (over || rec.tries.includes(p)) return
    const next = { id: m.id, tries: [...rec.tries, p], solved: p === right }
    setRec(next)
    saveGuess(day, next)
    if (next.solved) sound.right()
    else sound.wrong()
  }

  const share = async () => {
    const text = shareText(day, rec)
    try {
      if (navigator.share) await navigator.share({ text })
      else {
        await navigator.clipboard.writeText(text)
        setShared('Copied. Paste it anywhere.')
      }
    } catch {
      // Cancelled, or the clipboard isn't allowed. Nothing to do.
    }
  }

  const clues = [
    `It’s a ${kindLabel[m.kind].toLowerCase()} moment. The famous places on the map now have names.`,
    `It’s in ${m.primary_location.country}. The map has pulled back to show the towns around it.`,
  ]

  return (
    <div className="screen">
      <AppHeader where={`Moments #${day}`} onBack={() => back('/today')} />

      <main className="today guess">
        <div className="today__eyebrow">
          <span className="label">Today’s guess</span>
          <span className="label">
            {Math.min(rec.tries.length + (over ? 0 : 1), MAX_TRIES)} of {MAX_TRIES}
          </span>
        </div>

        <h2 className="headline">{over ? (rec.solved ? 'You got it.' : 'Not this time.') : 'Where is this?'}</h2>

        <div className="hero">
          <div className="hero__map guess__map">
            <CityMap
              key={over ? 'over' : wrong}
              momentId={m.id}
              label={over ? right : 'today’s mystery place'}
              detail={over ? 'full' : wrong === 0 ? 'bare' : wrong === 1 ? 'landmarks' : 'wide'}
              hide={[cityName(m.primary_location), m.primary_location.country, m.primary_location.region ?? ''].flatMap((n) => [n, ...n.split(/[\s-]+/)])}
            />
          </div>
          <YearRoll year={yearOf(m)} />
        </div>

        {!over && wrong > 0 && (
          <ul className="guess__clues" aria-live="polite">
            {clues.slice(0, wrong).map((c) => (
              <li key={c}>{c}</li>
            ))}
          </ul>
        )}

        <div className="guess__options" role="group" aria-label="Places">
          {options.map((p) => {
            const tried = rec.tries.includes(p)
            const state = p === right && (rec.solved || over) ? 'is-right' : tried ? 'is-wrong' : ''
            return (
              <button
                key={p}
                type="button"
                className={`guess__opt ${state}`}
                onClick={() => pick(p)}
                disabled={over || tried}
              >
                {p}
              </button>
            )
          })}
        </div>

        {over && (
          <div className="guess__result">
            <p className="guess__line">
              {rec.solved
                ? `${right}, in ${rec.tries.length === 1 ? 'one' : rec.tries.length === 2 ? 'two' : 'three'}.`
                : `It was ${right}.`}{' '}
              A new one tomorrow.
            </p>
            <p className="guess__squares" aria-hidden="true">
              {rec.tries.map((_, i) => (rec.solved && i === rec.tries.length - 1 ? '🟥' : '⬛')).join(' ')}
            </p>
            <div className="pill-row">
              <button type="button" className="pill" onClick={share}>
                Share result
              </button>
              <button type="button" className="pill pill--filled" onClick={() => go(`/today/m/${m.id}`)}>
                See the moment
              </button>
            </div>
            {shared && <p className="guess__shared">{shared}</p>}
          </div>
        )}

        {!over && (
          <button type="button" className="textlink guess__skip" onClick={() => go(`/today/m/${m.id}`)}>
            Skip and see the moment →
          </button>
        )}
      </main>

      <TabBar active="today" stamps={Object.keys(readPassport()).length} />
    </div>
  )
}
