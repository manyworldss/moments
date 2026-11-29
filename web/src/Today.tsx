import { CityMap } from './CityMap'
import { AppHeader, TabBar } from './components'
import {
  cityName,
  dayPick,
  films,
  kindLabel,
  placeLabel,
  readPassport,
  schedule,
  sports,
  titleOf,
  yearOf,
  type Kind,
  type Moment,
} from './data'
import { go } from './router'

/**
 * The home screen. One highlighted moment that everyone gets today, then two
 * doors: today's film and today's sport, each of which you can keep browsing.
 */
export function TodayHub({ today }: { today: Date }) {
  const highlight = dayPick(schedule, today)
  const doors: { kind: Kind; moment: Moment }[] = [
    { kind: 'film', moment: dayPick(films, today) },
    { kind: 'sport', moment: dayPick(sports, today) },
  ]
  const place = highlight.primary_location
  const year = yearOf(highlight)

  return (
    <div className="screen">
      <AppHeader where={today.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' })} />

      <main className="today hub">
        <div className="today__eyebrow">
          <span className="label">Today's moment</span>
          <span className={`label label--${highlight.kind === 'sport' ? 'sport' : 'red'}`}>{kindLabel[highlight.kind]}</span>
        </div>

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

        <div className="hub__or">
          <span className="label">Choose a film or sport</span>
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
