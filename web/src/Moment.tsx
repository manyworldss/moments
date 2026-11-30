import { useEffect } from 'react'
import { CityMap, YearRoll } from './CityMap'
import { stillFor } from './stills'
import { AppHeader, Fields, FilmFrame, Scoreboard, TabBar } from './components'
import {
  categoryLabel,
  cityName,
  formatCoords,
  formatDay,
  kindLabel,
  placeLabel,
  readPassport,
  stamp,
  titleOf,
  yearOf,
  type Moment,
} from './data'
import { go, type Tab } from './router'

type Props = {
  moment: Moment
  /** Small line above the title, e.g. "Today's film". */
  eyebrow: string
  /** The tab this was opened from; it stays lit in the tab bar. */
  tab: Tab
  onBack?: () => void
  /** Shown when browsing a door: steps to the next moment of the same kind. */
  onAnother?: () => void
  /** Header line; defaults to the moment's kind. */
  where?: string
}

/**
 * One moment, film or sport, in one layout. The title is the film or the
 * event, the place and year its subtitle, then the frame (or scoreboard), the
 * place on its map, and why it matters there.
 */
export function MomentScreen({ moment, eyebrow, tab, onBack, onAnother, where }: Props) {
  const place = moment.primary_location
  const year = yearOf(moment)
  const city = cityName(place) || place.country

  // Opening a moment stamps it into the passport.
  useEffect(() => stamp(moment.id, new Date()), [moment.id])

  const rows =
    moment.kind === 'film'
      ? [
          { label: 'Director', value: moment.film.director },
          { label: 'Language', value: moment.film.language },
          { label: 'Runtime', value: `${moment.film.runtime_minutes} min` },
        ]
      : [
          { label: 'Sport', value: moment.event.sport },
          { label: 'Event', value: moment.event.competition },
          { label: 'Venue', value: moment.event.venue },
          { label: 'Date', value: formatDay(moment.date) },
        ]

  return (
    <div className="screen">
      <AppHeader where={where ?? kindLabel[moment.kind]} onBack={onBack} />

      <main className="today" key={moment.id}>
        <div className="today__eyebrow">
          <span className="label">{eyebrow}</span>
          <span className={`label label--${moment.kind === 'sport' ? 'sport' : 'red'}`}>
            {moment.draft ? 'Draft · ' : ''}
            {categoryLabel[moment.category]}
          </span>
        </div>

        <header className="film-head">
          <h2 className="film-head__title">{titleOf(moment)}</h2>
          <p className="film-head__where">
            <span className={`film-head__pin film-head__pin--${moment.kind}`} aria-hidden="true" />
            {placeLabel(place)} <span className="hero__sep">/</span> {year}
          </p>
        </header>

        {moment.kind === 'film' ? (
          <FilmFrame
            aspect={moment.film.aspect_ratio}
            still={stillFor(moment.id)}
            alt={`A still from ${moment.film.title}`}
          />
        ) : <Scoreboard board={moment.event.board} />}

        <section className="place" aria-label="The place">
          <div className="place__head">
            <span className="label">The place</span>
            <button type="button" className="textlink" onClick={() => go(`/map/${moment.id}`)}>
              View on the map →
            </button>
          </div>
          <div className="hero">
            <button
              type="button"
              className="hero__map"
              onClick={() => go(`/map/${moment.id}`)}
              aria-label={`Show ${city} on the world map`}
            >
              <CityMap momentId={moment.id} label={`${city}, ${year}`} />
            </button>
            <YearRoll year={year} />
          </div>
          <div className="hero__tags">
            <div>
              <span className="tag">Location</span>
              <p className="hero__value">{placeLabel(place, ' | ')}</p>
              <p className="hero__sub">{formatCoords(place.coordinates)}</p>
            </div>
            <div className="hero__right">
              <span className="tag">Year set</span>
              <p className="hero__sub">
                {moment.kind === 'film' ? `Released ${moment.year_released}` : formatDay(moment.date)}
              </p>
            </div>
          </div>
        </section>

        <Fields rows={rows} />

        <p className="thesis">{moment.location_thesis}</p>

        <div className={onAnother ? 'pill-row' : 'pill-row pill-row--one'}>
          {onAnother && (
            <button type="button" className="pill" onClick={onAnother}>
              Another {kindLabel[moment.kind].toLowerCase()}
            </button>
          )}
          {/* The trip (deep context) is built in a later milestone. */}
          <button type="button" className="pill pill--filled" aria-disabled="true" title="The trip comes next">
            Take the trip
          </button>
        </div>
      </main>

      <TabBar active={tab} stamps={Object.keys(readPassport()).length} />
    </div>
  )
}
