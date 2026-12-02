import { useEffect, type CSSProperties } from 'react'
import { DepartureBoard, TypeIn } from './Arrival'
import { useArrival } from './useArrival'
import { CityMap, YearRoll } from './CityMap'
import { linksFor } from './links'
import { AlsoHere, PairedWith, WhereWereYou } from './MomentExtras'
import { SongPlayer } from './Song'
import { focusFor, stillFor } from './stills'
import { photoFor } from './photos'
import { AppHeader, Fields, FilmFrame, SaveButton, Scoreboard, TabBar } from './components'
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
export function MomentScreen({ moment, eyebrow, tab, onBack, onAnother, where: whereLabel }: Props) {
  const place = moment.primary_location
  const year = yearOf(moment)
  const city = cityName(place) || place.country

  // Opening a moment stamps it into the passport.
  useEffect(() => stamp(moment.id, new Date()), [moment.id])
  const { phase, skip } = useArrival(moment.id)
  const arriving = phase !== 'done'
  // Parts that animate on arrival remount when the board lifts, so they play in view.
  const entered = phase === 'board' ? 'wait' : 'in'
  const title = titleOf(moment)
  const links = linksFor(moment.id)
  const photo = moment.kind === 'film' ? undefined : photoFor(moment.id)
  const where = `${placeLabel(place)} / ${year}`
  const at = (n: number) => ({ '--n': n }) as CSSProperties
  // The read, split into sentences that fade in one after another.
  const sentences = (moment.read ?? []).map((p) => p.split(/(?<=[.!?”])\s+/))
  const starts = sentences.map((_, i) => sentences.slice(0, i).reduce((sum, s) => sum + s.length, 0))
  const paras = sentences.map((list, i) => list.map((text, k) => ({ text, n: starts[i] + k })))
  const line = sentences.reduce((sum, s) => sum + s.length, 0)

  const rows =
    moment.kind === 'film'
      ? [
          { label: 'Director', value: moment.film.director },
          { label: 'Language', value: moment.film.language },
          { label: 'Runtime', value: `${moment.film.runtime_minutes} min` },
        ]
      : moment.kind === 'sport'
        ? [
            { label: 'Sport', value: moment.event.sport },
            { label: 'Event', value: moment.event.competition },
            { label: 'Venue', value: moment.event.venue },
            { label: 'Date', value: formatDay(moment.date) },
          ]
        : [
            { label: 'Artist', value: moment.event.people.join(', ') },
            { label: moment.event.date_label ? 'Album' : 'Event', value: moment.event.competition },
            { label: moment.event.date_label ? 'Where' : 'Venue', value: moment.event.venue },
            { label: moment.event.date_label ?? 'Date', value: formatDay(moment.date) },
          ]

  return (
    <div className="screen">
      <AppHeader where={whereLabel ?? kindLabel[moment.kind]} onBack={onBack} />
      {arriving && (
        <DepartureBoard
          city={city}
          year={String(year)}
          kind={kindLabel[moment.kind]}
          leaving={phase === 'enter'}
          onSkip={skip}
        />
      )}

      <main
        className={`today${arriving ? ` arrive arrive--${phase}` : ''}`}
        key={moment.id}
        onPointerDownCapture={phase === 'enter' ? skip : undefined}
      >
        <div className="today__eyebrow arrive-item" style={at(-6)}>
          <span className="label">{eyebrow}</span>
          <span className={`label label--${moment.kind === 'film' ? 'red' : moment.kind}`}>
            {moment.draft ? 'Draft · ' : ''}
            {categoryLabel[moment.category]}
          </span>
        </div>

        <header className="film-head">
          <h2 className="film-head__title">{arriving ? <TypeIn text={title} /> : title}</h2>
          <p className="film-head__where">
            <span className={`film-head__pin film-head__pin--${moment.kind}`} aria-hidden="true" />
            {arriving ? <TypeIn text={where} from={title.length + 4} /> : where}
          </p>
          <SaveButton id={moment.id} title={title} />
        </header>

        {moment.kind === 'film' ? (
          <FilmFrame
            aspect={moment.film.aspect_ratio}
            still={stillFor(moment.id)}
            focus={focusFor(moment.id)}
            alt={`A still from ${moment.film.title}`}
            develop={phase === 'board' ? 'hold' : phase === 'enter' ? 'run' : undefined}
          />
        ) : (
          <>
            <Scoreboard key={entered} board={moment.event.board} kind={moment.kind} />
            {photo && (
              <figure className="photo arrive-item" style={at(-2)}>
                <FilmFrame
                  aspect={photo.aspect}
                  still={photo.src}
                  focus={photo.focus}
                  alt={photo.caption}
                  showRatio={false}
                  credit={
                    <>
                      {photo.caption}.{' '}
                      <a href={photo.source} target="_blank" rel="noopener noreferrer">
                        Photo: {photo.author}
                      </a>
                      , {photo.license_url ? (
                        <a href={photo.license_url} target="_blank" rel="noopener noreferrer">
                          {photo.license}
                        </a>
                      ) : (
                        photo.license
                      )}
                      , via Wikimedia Commons
                    </>
                  }
                />
              </figure>
            )}
          </>
        )}

        {links.song && (
          <div className="arrive-item" style={at(-1)}>
            <SongPlayer key={moment.id} song={links.song} />
          </div>
        )}

        {moment.read && (
          <section className="read" aria-label="About this moment">
            {moment.read.map((para, i) => (
              <p key={i}>
                {arriving
                  ? paras[i].map((l) => (
                      <span key={l.n} className="arrive-line" style={at(l.n)}>
                        {l.text}{' '}
                      </span>
                    ))
                  : para}
              </p>
            ))}
            {moment.read_draft && <p className="read__note label">Draft, not yet checked</p>}
          </section>
        )}

        <section className="place arrive-item" style={at(line + 1)} aria-label="The place">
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
              <CityMap key={entered} momentId={moment.id} label={`${city}, ${year}`} />
            </button>
            <YearRoll key={entered} year={year} />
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

        <div className="arrive-item" style={at(line + 2)}>
          <Fields rows={rows} />
          {(links.tmdb || links.imdb) && (
            <p className="outlinks">
              {links.tmdb && (
                <a className="textlink" href={`https://letterboxd.com/tmdb/${links.tmdb}/`} target="_blank" rel="noopener noreferrer">
                  Letterboxd ↗
                </a>
              )}
              {links.imdb && (
                <a className="textlink" href={`https://www.imdb.com/title/${links.imdb}/`} target="_blank" rel="noopener noreferrer">
                  IMDb ↗
                </a>
              )}
            </p>
          )}
        </div>

        {!moment.read && <p className="thesis">{moment.location_thesis}</p>}

        <WhereWereYou key={moment.id} moment={moment} />

        <PairedWith moment={moment} tab={tab} />

        <AlsoHere moment={moment} tab={tab} />

        {onAnother && (
          <div className="pill-row pill-row--one">
            <button type="button" className="pill" onClick={onAnother}>
              Another {kindLabel[moment.kind].toLowerCase()}
            </button>
          </div>
        )}
      </main>

      <TabBar active={tab} stamps={Object.keys(readPassport()).length} />
    </div>
  )
}
