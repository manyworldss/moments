import { AppHeader, TabBar } from './components'
import { cityName, kindLabel, readPassport, schedule, titleOf, yearOf, type Moment } from './data'
import { go } from './router'

/**
 * Every moment you open stamps its city and year here, on this device only.
 * Pages fill up as a record of where (and when) you've been.
 */
export function Passport() {
  const book = readPassport()
  const done = schedule.filter((m) => book[m.id])
  const left = schedule.length - done.length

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
