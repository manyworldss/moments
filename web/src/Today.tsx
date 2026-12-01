import { CityMap } from './CityMap'
import { AppHeader, TabBar } from './components'
import {
  cityName,
  dayPick,
  KINDS,
  listOf,
  kindLabel,
  placeLabel,
  readPassport,
  titleOf,
  yearOf,
  type Kind,
  type Moment,
} from './data'
import { dayNumber, MAX_TRIES, onThisDay, readGuess, todaysMoment, weekDate, weekDay, weekOf } from './extras'
import { DepartureGreeting } from './Departure'
import { useDeparture } from './useDeparture'
import { go } from './router'

/**
 * The home screen. One highlighted moment that everyone gets today, then three
 * doors: today's film, sport and music, each of which you can keep browsing.
 */
export function TodayHub({ today }: { today: Date }) {
  const highlight = todaysMoment(today)
  const day = dayNumber(today)
  const guess = readGuess(day)
  const played = guess && (guess.solved || guess.tries.length >= MAX_TRIES)
  const week = weekOf(today)
  const anniversaries = onThisDay(today)
  const stamps = readPassport()
  const doors: { kind: Kind; moment: Moment }[] = KINDS.map((kind) => ({ kind, moment: dayPick(listOf(kind), today) }))
  const place = highlight.primary_location
  const year = yearOf(highlight)
  const departure = useDeparture(today)

  return (
    <div className={`screen depart-screen depart-screen--${departure.phase}`}>
      {departure.phase !== 'done' && (
        <DepartureGreeting today={today} leaving={departure.phase === 'enter'} onSkip={departure.skip} />
      )}
      <AppHeader where={today.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' })} />

      <main className="today hub">
        <div className="today__eyebrow">
          <span className="label">Today's moment</span>
          {/* Hidden until today's guess is played, so it isn't a clue. */}
          {played && (
            <span className={`label label--${highlight.kind === 'film' ? 'red' : highlight.kind}`}>{kindLabel[highlight.kind]}</span>
          )}
        </div>

        {week && (
          <section className="week" aria-label={`This week: ${week.title}`}>
            <span className="label label--red">This week</span>
            <h2 className="week__title">{week.title}</h2>
            <p className="week__intro">{week.intro}</p>
            <ul className="week__list">
              {week.moments.map((w, k) => {
                const at = weekDay(week, today)
                // Later days stay hidden, and today's waits until the guess is played.
                if (k > at || (k === at && !played)) {
                  return (
                    <li key={w.id}>
                      <div className="week__item is-hidden">
                        <span className="week__check" aria-hidden="true" />
                        <span className="week__name">{k === at ? 'Today’s moment' : 'Still to come'}</span>
                        <span className="week__where">
                          {k === at
                            ? 'Guess it first'
                            : weekDate(week, k).toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short' })}
                        </span>
                      </div>
                    </li>
                  )
                }
                return (
                  <li key={w.id}>
                    <button type="button" className={`week__item${stamps[w.id] ? ' is-seen' : ''}`} onClick={() => go(`/today/m/${w.id}`)}>
                      <span className="week__check" aria-hidden="true">
                        {stamps[w.id] ? '✓' : ''}
                      </span>
                      <span className="week__name">{titleOf(w)}</span>
                      <span className="week__where">
                        {cityName(w.primary_location) || w.primary_location.country} / {yearOf(w)}
                      </span>
                    </button>
                  </li>
                )
              })}
            </ul>
            <p className="week__count label">
              {week.moments.filter((w) => stamps[w.id]).length} of {week.moments.length} seen
            </p>
          </section>
        )}

        {played ? (
          <>
            <button type="button" className="feature" onClick={() => go(`/today/m/${highlight.id}`)}>
              <span className="feature__map">
                <CityMap momentId={highlight.id} label={`${cityName(place) || place.country}, ${year}`} />
              </span>
              <span className="feature__body">
                <span className="feature__title">{titleOf(highlight)}</span>
                <span className="film-head__where">
                  <span className={`film-head__pin film-head__pin--${highlight.kind}`} aria-hidden="true" />
                  {placeLabel(place)} <span className="hero__sep">/</span> {year}
                </span>
                <span className="feature__thesis">{highlight.location_thesis}</span>
                <span className="feature__go">View moment →</span>
              </span>
            </button>
            <button type="button" className="hub__result" onClick={() => go('/today/guess')}>
              {guess.solved ? `You guessed it in ${guess.tries.length}.` : 'You didn’t guess this one.'} See your result →
            </button>
          </>
        ) : (
          <button type="button" className="feature feature--guess" onClick={() => go('/today/guess')}>
            <span className="feature__map">
              <CityMap momentId={highlight.id} label="today’s mystery place" detail="bare" />
            </span>
            <span className="feature__body">
              <span className="label">Moments #{day}</span>
              <span className="feature__title">Where is this?</span>
              <span className="feature__thesis">
                A map with no names, from {year}. Guess the place in three tries, then see the moment.
              </span>
              <span className="feature__go">Play today’s guess →</span>
            </span>
          </button>
        )}

        <button type="button" className="saveone-card" onClick={() => go('/today/save')}>
          <span className="saveone-card__stack" aria-hidden="true">
            <span />
            <span />
            <span />
          </span>
          <span className="saveone-card__body">
            <span className="label label--red">Save one</span>
            <span className="saveone-card__title">Six films, one year. Keep one.</span>
            <span className="feature__go">Play →</span>
          </span>
        </button>

        {anniversaries.map((a) => (
          <button key={a.id} type="button" className="onthisday" onClick={() => go(`/today/m/${a.id}`)}>
            <span className="label label--red">On this day</span>
            <span className="onthisday__title">{titleOf(a)}</span>
            <span className="onthisday__when">
              {today.getFullYear() - Number(a.date.slice(0, 4))} years ago today · {cityName(a.primary_location) || a.primary_location.country}
            </span>
          </button>
        ))}

        <div className="hub__or">
          <span className="label">Choose film, sport or music</span>
        </div>

        <div className="doors">
          {doors.map(({ kind, moment }) => (
            <button key={kind} type="button" className={`door door--${kind}`} onClick={() => go(`/today/${kind}`)}>
              <span className="door__icon" aria-hidden="true" />
              <span className="door__kind">{kindLabel[kind]}</span>
              <span className="door__title">{titleOf(moment)}</span>
              <span className="door__where">
                {cityName(moment.primary_location) || moment.primary_location.country} / {yearOf(moment)}
              </span>
            </button>
          ))}
        </div>

        <button type="button" className="pill" onClick={() => go('/map')}>
          View the world map
        </button>
      </main>

      <TabBar active="today" stamps={Object.keys(readPassport()).length} />
    </div>
  )
}
