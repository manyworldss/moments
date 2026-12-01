import { useCallback, useState } from 'react'
import { dayPick, getMoment, kindLabel, listOf, type Kind } from './data'
import { Explore } from './Explore'
import { todaysMoment } from './extras'
import { Guess } from './Guess'
import { SaveOne } from './SaveOne'
import { MomentScreen } from './Moment'
import { Passport } from './Passport'
import { back, go, useRoute, type Tab } from './router'
import { TodayHub } from './Today'
import { Welcome } from './Welcome'

const WELCOMED = 'moments.welcomed'

// `?reset` clears everything Moments keeps on this device (welcome, passport,
// saved, theme, arrivals) and starts again from the opening screen.
if (new URLSearchParams(window.location.search).has('reset')) {
  try {
    Object.keys(localStorage)
      .filter((k) => k.startsWith('moments.'))
      .forEach((k) => localStorage.removeItem(k))
  } catch {
    // Private mode: nothing was kept anyway.
  }
  delete document.documentElement.dataset.theme
  window.history.replaceState(null, '', '/?welcome')
}

// `?moment=<id>` (older preview links) opens that moment.
{
  const id = new URLSearchParams(window.location.search).get('moment')
  if (id && !window.location.hash) window.location.replace(`#/today/m/${id}`)
}

/** First visit (or `?welcome`) starts with the welcome; links to a moment skip it. Stored on this device only. */
function firstPhase(): 'welcome' | 'app' {
  const q = new URLSearchParams(window.location.search)
  if (q.has('welcome')) return 'welcome'
  if (q.has('moment') || window.location.hash.length > 2) return 'app'
  try {
    return localStorage.getItem(WELCOMED) ? 'app' : 'welcome'
  } catch {
    return 'app'
  }
}

// `?welcome=2` opens the welcome at step 2 (1-based), for previewing.
function welcomeStart(): number {
  const v = Number(new URLSearchParams(window.location.search).get('welcome'))
  return Number.isInteger(v) && v > 0 ? v - 1 : -1
}

// `?date=2027-07-23` pretends it's that day, for trying the game, weeks and on this day.
function todayOrOverride(): Date {
  const v = new URLSearchParams(window.location.search).get('date')
  const m = v?.match(/^(\d{4})-(\d{2})-(\d{2})$/)
  return m ? new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 12) : new Date()
}

const fromLabel: Record<Tab, string> = { today: "Today's moment", map: 'From the map', passport: 'Stamped' }

export default function App() {
  const [today] = useState(todayOrOverride)
  const [phase, setPhase] = useState<'welcome' | 'app'>(firstPhase)
  const [steps, setSteps] = useState<Record<Kind, number>>({ film: 0, sport: 0, music: 0 })
  const route = useRoute()

  const finishWelcome = useCallback(() => {
    try {
      localStorage.setItem(WELCOMED, '1')
    } catch {
      // Private mode: show the welcome again next time, nothing else breaks.
    }
    // Take a trip: straight to today's moment, which arrives with its board.
    go(`/today/m/${todaysMoment(todayOrOverride()).id}`)
    setPhase('app')
  }, [])

  if (phase === 'welcome') {
    return (
      <div className="shell dots">
        <Welcome onDone={finishWelcome} start={welcomeStart()} />
      </div>
    )
  }

  const [first, a, b] = route
  const tab: Tab = first === 'map' || first === 'passport' ? first : 'today'
  let screen

  if (a === 'm' && b && getMoment(b)) {
    const m = getMoment(b)!
    const eyebrow = tab === 'today' && m.id === todaysMoment(today).id ? fromLabel.today : tab === 'today' ? kindLabel[m.kind] : fromLabel[tab]
    screen = <MomentScreen moment={m} tab={tab} eyebrow={eyebrow} onBack={() => back(`/${tab}`)} />
  } else if (tab === 'today' && a === 'save') {
    screen = <SaveOne />
  } else if (tab === 'today' && a === 'guess') {
    screen = <Guess today={today} />
  } else if (tab === 'today' && (a === 'film' || a === 'sport' || a === 'music')) {
    const kind = a
    const m = dayPick(listOf(kind), today, steps[kind])
    screen = (
      <MomentScreen
        moment={m}
        tab="today"
        eyebrow={steps[kind] === 0 ? `Today's ${kind}` : `Another ${kind}`}
        onBack={() => back('/today')}
        onAnother={() => setSteps((s) => ({ ...s, [kind]: s[kind] + 1 }))}
      />
    )
  } else if (tab === 'map') {
    screen = <Explore key={a ?? ''} focus={a && getMoment(a) ? a : undefined} />
  } else if (tab === 'passport') {
    screen = <Passport start={a === 'saved' || a === 'notes' ? a : 'stamps'} />
  } else {
    screen = <TodayHub today={today} />
  }

  return (
    <div className="shell dots">
      {screen}
    </div>
  )
}
