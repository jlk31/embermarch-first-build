import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register, SessionRateLimit } from 'claude-code'

const lastRequestAt = atom({ plugin: 'master-bar', key: 'lastRequestAt' } as const, null)
const model = atom({ plugin: 'master-bar', key: 'model' } as const, null)
const tick = atom({ plugin: 'master-bar', key: 'tick' } as const, 0)
// When a Master prompt rewrite started; null when none runs. Replaces the old boolean
// `isRewriting` key, which a cut-off press could leave stuck at true: new code never reads it.
const rewritingSince = atom({ plugin: 'master-bar', key: 'rewritingSince' } as const, null)

// The cache stays warm for an hour after the last main-thread request.
export const CACHE_TTL_MS = 60 * 60 * 1000

// A rewrite is abandoned after this long, so the model call is bounded below it.
export const REWRITE_TIMEOUT_MS = 120_000
export const REWRITE_STALE_MS = REWRITE_TIMEOUT_MS + 30_000

// The one reading of session state that both a fresh session and one carrying
// values from older code or a cut-off press go through: wrong types count as unset.
export const asStamp = (v: unknown): number | null =>
  typeof v === 'number' && Number.isFinite(v) ? v : null

export const isBusy = (since: unknown, now: number) => {
  const t = asStamp(since)
  return t !== null && now - t >= 0 && now - t < REWRITE_STALE_MS
}

const RINGS = ['○', '◔', '◑', '◕', '●']

export const ring = (pct: number | undefined) =>
  pct === undefined ? '○' : RINGS[Math.min(4, Math.max(0, Math.round(pct / 25)))]

export const ringColor = (pct: number | undefined) =>
  pct === undefined ? 'inactive' : pct >= 90 ? 'error' : pct >= 70 ? 'warning' : 'success'

export const cacheLabel = (stored: unknown, now: number) => {
  const lastAt = asStamp(stored)
  if (lastAt === null) return { text: 'cache cold', isWarm: false }
  const left = lastAt + CACHE_TTL_MS - now
  if (left <= 0) return { text: 'cache cold', isWarm: false }
  return { text: `cache warm ${Math.ceil(left / 60000)}m`, isWarm: true }
}

const SYSTEM = `You rewrite a draft prompt for Claude Code, an AI coding agent, into a stronger, more ambitious version.
Keep the author's intent, facts, names, paths and constraints exactly. Then raise the bar: state the goal and what done looks like,
ask for the complete, polished result rather than a minimal one, name edge cases, tests or verification to run, and say what to report back.
Be concrete; do not invent requirements that contradict the draft. Write in the author's voice, second person to the agent.
Reply with the rewritten prompt only: no preface, no quotes, no commentary.`

const pctOf = (limits: SessionRateLimit[], kind: string) =>
  limits.find(l => l.kind === kind)?.percentUsed

async function masterPrompt($: EngineInterface) {
  const { text: draft } = await $.prompt.read()
  if (!draft.trim()) {
    $.ui.toast('Type a draft first, then press Master prompt')
    return
  }
  // Claim the slot atomically: update retries on a version miss, so two presses can't both start.
  const now = await $.clock.now()
  let claimed = false
  await update($, rewritingSince, since => {
    // Decided afresh on every attempt: update retries after losing a race, and only the last attempt counts.
    claimed = !isBusy(since, now)
    return claimed ? now : since
  })
  if (!claimed) return
  try {
    const m = await read($, model)
    const r = await $.model.complete({
      model: typeof m === 'string' && m !== '' ? m : 'opus',
      system: SYSTEM,
      prompt: `<draft>\n${draft}\n</draft>`,
      maxTokens: 4000,
      timeoutMs: REWRITE_TIMEOUT_MS,
    })
    if (!r.isAnswered) {
      $.ui.toast(`Master prompt failed: ${r.reason}`)
      return
    }
    // Don't clobber edits the person made while the model was working.
    if ((await $.prompt.read()).text !== draft) {
      $.ui.toast('Draft changed while rewriting; left it as is')
      return
    }
    const filled = await $.prompt.fill({ text: r.text.trim(), mode: 'replace' })
    if (!filled.isFilled) $.ui.toast('Could not put the rewrite in the prompt box')
  } finally {
    // Only clear our own claim, never a newer one.
    await update($, rewritingSince, since => (since === now ? null : since))
  }
}

// A press dispatch has a 10 s budget; the model call outlives it, so the press only
// starts the rewrite on its own timer dispatch and returns at once.
function startMasterPrompt($: EngineInterface) {
  $.clock.after(0, () => void masterPrompt($).catch(() => $.ui.toast('Master prompt failed')))
}

export const register: Register = on => {
  let timer: { cancel: () => void } | undefined

  on('session.start', async ($, e, next) => {
    timer?.cancel()
    // Redraw once a minute so the cache countdown moves.
    timer = $.clock.every(60_000, () => void update($, tick, n => n + 1))
    return next(e)
  })

  // Main-loop requests only: subagents keep caches of their own.
  on('turn.step', async function* ($, e, next) {
    if (e.agentId === undefined) {
      const now = await $.clock.now()
      await update($, lastRequestAt, () => now)
      await update($, model, () => e.model)
    }
    return yield* next(e)
  })

  // Context or usage moved: bump tick so the bar redraws with new numbers.
  on('session.measure', async ($, e, next) => {
    await update($, tick, n => n + 1)
    return next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (e.props.hasSurvey) return next(e)
    // Other mods (ponytail's band) share this slot: keep their row and stack ours above it.
    // next(e) rejects only when nothing answers beneath (the test harness).
    const below = await next(e).catch(() => undefined)
    await read($, tick) // subscribe: redraw on every tick
    const [usage, lastAt, now, busy] = await Promise.all([
      $.session.usage(),
      read($, lastRequestAt),
      $.clock.now(),
      read($, rewritingSince),
    ])
    const ctx = usage.context.percent
    const five = pctOf(usage.rateLimits, 'five_hour')
    const seven = pctOf(usage.rateLimits, 'seven_day')
    const cache = cacheLabel(lastAt, now)
    const { Box, Text, Button } = $.ui.resolve(e)

    const gauge = (label: string, pct: number | undefined) => (
      <Text>
        <Text color={ringColor(pct)}>{ring(pct)}</Text>
        {` ${label} ${pct === undefined ? '–' : `${Math.round(pct)}%`}  `}
      </Text>
    )

    const mine = (
      <Box flexDirection="row">
        {gauge('ctx', ctx)}
        {gauge('5h', five)}
        {gauge('7d', seven)}
        <Text color={cache.isWarm ? 'warning' : 'suggestion'}>{cache.isWarm ? '♨ ' : '❄ '}{cache.text}  </Text>
        <Button
          key="master-prompt"
          label={isBusy(busy, now) ? 'Rewriting…' : 'Master prompt'}
          onPress={() => startMasterPrompt($)}
        />
      </Box>
    )
    return below ? <Box flexDirection="column">{mine}{below}</Box> : mine
  })
}
