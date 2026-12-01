import { useState } from 'react'
import { AppHeader, TabBar } from './components'
import { cityName, getMoment, kindLabel, placeLabel, readPassport, schedule, titleOf, yearOf, type Moment } from './data'
import { go } from './router'
import { useNotes } from './notes'
import { useSaved } from './saved'
import { setSound, useSoundOn } from './sound'

/**
 * Every moment you open stamps its city and year here, on this device only.
 * Pages fill up as a record of where (and when) you've been.
 */
type View = 'stamps' | 'saved' | 'notes'

export function Passport({ start = 'stamps' }: { start?: View }) {
  const book = readPassport()
  const done = schedule.filter((m) => book[m.id])
  const left = schedule.length - done.length
  const saved = useSaved()
    .map(getMoment)
    .filter((m): m is Moment => !!m)
  const notes = useNotes()
  const soundOn = useSoundOn()
  const noted = Object.entries(notes)
    .sort(([, a], [, b]) => b.updated.localeCompare(a.updated))
    .map(([id, n]) => ({ m: getMoment(id), n }))
    .filter((x): x is { m: Moment; n: (typeof notes)[string] } => !!x.m)
  const [view, setView] = useState<View>(start)

  return (
    <div className="screen">
      <AppHeader where="Passport" />

      <main className="today passport">
        <div>
          <h2 className="headline">
            {done.length} {done.length === 1 ? 'place' : 'places'}
            <br />
            visited.
          </h2>
          <p className="passport__intro">
            Each moment you open adds a stamp with its city and year. Your passport is saved on this device only.
          </p>
        </div>

        <div className="segmented" role="group" aria-label="Show">
          {(['stamps', 'saved', 'notes'] as const).map((v) => (
            <button
              key={v}
              type="button"
              className="segmented__opt"
              aria-pressed={view === v}
              onClick={() => setView(v)}
            >
              {v === 'stamps' ? `Stamps · ${done.length}` : v === 'saved' ? `Saved · ${saved.length}` : `Notes · ${noted.length}`}
            </button>
          ))}
        </div>

        {view === 'stamps' ? (
          <>
            <div className="stamps">
              {schedule.map((m) =>
                book[m.id] ? (
                  <StampCard key={m.id} m={m} on={book[m.id]} />
                ) : (
                  <div key={m.id} className="stamp stamp--blank" aria-hidden="true">
                    <span>?</span>
                  </div>
                ),
              )}
            </div>

            {left > 0 && (
              <p className="passport__left label">
                {left} left to visit ·{' '}
                <button type="button" className="textlink" onClick={() => go('/map')}>
                  View the map →
                </button>
              </p>
            )}
          </>
        ) : view === 'notes' ? (
          noted.length ? (
            <ul className="saved" aria-label="Your notes">
              {noted.map(({ m, n }) => (
                <li key={m.id}>
                  <button type="button" className="saved__row" onClick={() => go(`/passport/m/${m.id}`)}>
                    <span className={`saved__kind saved__kind--${m.kind}`}>{kindLabel[m.kind]}</span>
                    <span className="saved__title">{titleOf(m)}</span>
                    <span className="saved__note">{n.text}</span>
                    <span className="saved__go" aria-hidden="true">
                      →
                    </span>
                  </button>
                </li>
              ))}
            </ul>
          ) : (
            <p className="saved__empty">
              No notes yet. Under each moment there’s a “Where were you?” box. What you write there shows up here, on this
              device only.
            </p>
          )
        ) : saved.length ? (
          <ul className="saved" aria-label="Saved moments">
            {saved.map((m) => (
              <li key={m.id}>
                <button type="button" className="saved__row" onClick={() => go(`/passport/m/${m.id}`)}>
                  <span className={`saved__kind saved__kind--${m.kind}`}>{kindLabel[m.kind]}</span>
                  <span className="saved__title">{titleOf(m)}</span>
                  <span className="saved__where">
                    {placeLabel(m.primary_location)} / {yearOf(m)}
                  </span>
                  <span className="saved__go" aria-hidden="true">
                    →
                  </span>
                </button>
              </li>
            ))}
          </ul>
        ) : (
          <p className="saved__empty">
            Nothing saved yet. Tap the heart on a moment and it will show up here, saved on this device only.
          </p>
        )}
        <button type="button" className="textlink passport__sound" onClick={() => setSound(!soundOn)}>
          Sounds: {soundOn ? 'on' : 'off'}
        </button>
        <p className="credits">
          Film data and images from TMDB. This product uses the TMDB API but is not endorsed or certified by TMDB.
          City maps © OpenStreetMap contributors. Song previews from Apple Music.
        </p>
      </main>

      <TabBar active="passport" stamps={done.length} />
    </div>
  )
}

// A slight tilt per stamp, the same every time, like they were pressed by hand.
const tilt = (id: string) => ([...id].reduce((a, c) => a + c.charCodeAt(0), 0) % 11) - 5

function StampCard({ m, on }: { m: Moment; on: string }) {
  const [y, mo, d] = on.split('-').map(Number)
  const visited = new Date(y, mo - 1, d).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' })
  return (
    <button
      type="button"
      className={`stamp stamp--${m.kind}`}
      style={{ rotate: `${tilt(m.id)}deg` }}
      onClick={() => go(`/passport/m/${m.id}`)}
      aria-label={`${titleOf(m)}, ${cityName(m.primary_location) || m.primary_location.country} ${yearOf(m)}. Visited ${visited}.`}
    >
      <span className="stamp__kind">{kindLabel[m.kind]}</span>
      <span className="stamp__city">{cityName(m.primary_location) || m.primary_location.country}</span>
      <span className="stamp__year">{yearOf(m)}</span>
      <span className="stamp__title">{titleOf(m)}</span>
      <span className="stamp__date">{visited}</span>
    </button>
  )
}
