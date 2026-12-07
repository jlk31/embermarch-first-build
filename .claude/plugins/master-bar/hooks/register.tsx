import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register, SessionRateLimit } from 'claude-code'

const lastRequestAt = atom({ plugin: 'master-bar', key: 'lastRequestAt' } as const, null)
const model = atom({ plugin: 'master-bar', key: 'model' } as const, null)
const tick = atom({ plugin: 'master-bar', key: 'tick' } as const, 0)
// When a Master prompt rewrite started; null when none runs. Replaces the old boolean
// `isRewriting` key, which a cut-off press could leave stuck at true: new code never reads it.
const rewritingSince = atom({ plugin: 'master-bar', key: 'rewritingSince' } as const, null)
// When Master prompt was armed to rewrite the next prompt sent; null when not armed.
const armedSince = atom({ plugin: 'master-bar', key: 'armedSince' } as const, null)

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

// Where a session is hosted by an app (the desktop app, claude.ai/code, mobile, a cloud session
// in any of them), the draft lives in the app's own box and $.prompt.read() answers ''. The one
// path that carries the app's text into the session is a submission, so there a press arms
// Master prompt and the next prompt the person sends is rewritten instead of sent.
export const ARM_TTL_MS = 10 * 60_000

export const isArmed = (since: unknown, now: number) => {
  const t = asStamp(since)
  return t !== null && now - t >= 0 && now - t < ARM_TTL_MS
}

// A prompt the person typed and sent: not a slash command, a plugin's or the engine's own.
export const isPersonsDraft = (e: {
  text: string
  isMeta?: true
  command?: unknown
  origin: { kind: string }
}) => !e.isMeta && e.command === undefined && e.text.trim() !== '' && ['composer', 'bridge', 'sdk'].includes(e.origin.kind)

// How a finished rewrite goes back: over the draft it came from, after an empty box (or one an
// app holds, which reads as empty), and never over a different draft the person typed meanwhile.
export const fillMode = (current: string, draft: string): 'replace' | 'append' | null =>
  current === draft ? 'replace' : current.trim() === '' ? 'append' : null

async function handBack($: EngineInterface, text: string, why: string) {
  const copied = await $.ui.copy({ text }).catch(() => undefined)
  $.ui.toast(copied?.isCopied ? `${why}: the rewrite is on your clipboard` : `${why}; the rewrite could not be copied either`)
}

async function rewriteDraft($: EngineInterface, draft: string) {
  // Claim the slot atomically: update retries on a version miss, so two rewrites can't both start.
  const now = await $.clock.now()
  let claimed = false
  await update($, rewritingSince, since => {
    // Decided afresh on every attempt: update retries after losing a race, and only the last attempt counts.
    claimed = !isBusy(since, now)
    return claimed ? now : since
  })
  if (!claimed) {
    $.ui.toast('Master prompt is already rewriting a draft')
    return
  }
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
      $.ui.toast(r.reason === 'aborted' ? 'Master prompt timed out; your draft is unchanged' : `Master prompt failed: ${r.reason}`)
      return
    }
    const rewrite = r.text.trim()
    const mode = fillMode((await $.prompt.read()).text, draft)
    if (mode === null) {
      await handBack($, rewrite, 'You changed the draft while it was rewriting')
      return
    }
    const filled = await $.prompt.fill({ text: rewrite, mode })
    if (filled.isFilled) $.ui.toast('Master prompt: rewrite is in the prompt box; read it, then send')
    else if (filled.refusal !== 'unanswered') await handBack($, rewrite, 'The prompt box would not take the rewrite')
  } finally {
    // Only clear our own claim, never a newer one.
    await update($, rewritingSince, since => (since === now ? null : since))
  }
}

async function masterPrompt($: EngineInterface) {
  const { text: draft } = await $.prompt.read()
  if (draft.trim()) return rewriteDraft($, draft)
  // Nothing readable: the box is empty, or an app holds it. Toggle arming for the next send.
  const now = await $.clock.now()
  let armed = false
  await update($, armedSince, since => {
    armed = !isArmed(since, now)
    return armed ? now : null
  })
  $.ui.toast(armed ? 'Master prompt is on: send your draft and it comes back rewritten, not sent' : 'Master prompt cancelled')
}

// A press dispatch has a 10 s budget; the model call outlives it, so the press only
// starts the work on its own timer dispatch and returns at once.
function startMasterPrompt($: EngineInterface) {
  $.clock.after(0, () => void masterPrompt($).catch(() => $.ui.toast('Master prompt failed')))
}

function startRewrite($: EngineInterface, draft: string) {
  $.clock.after(0, () => void rewriteDraft($, draft).catch(() => $.ui.toast('Master prompt failed')))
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

  // Armed: the person's next prompt is rewritten and put back instead of going to the model.
  on('prompt.submit', async ($, e, next) => {
    if (!isPersonsDraft(e)) return next(e)
    const now = await $.clock.now()
    let took = false
    await update($, armedSince, since => {
      took = isArmed(since, now)
      return took ? null : since
    })
    if (!took) return next(e)
    if ((e.attachments?.length ?? 0) > 0) {
      $.ui.toast('Master prompt skipped this prompt: it has attachments, so it was sent as is')
      return next(e)
    }
    startRewrite($, e.text)
    return { drop: 'Master prompt is rewriting this draft instead of sending it' }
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
    const armed = isArmed(await read($, armedSince), now)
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
          label={isBusy(busy, now) ? 'Rewriting…' : armed ? 'Cancel Master prompt' : 'Master prompt'}
          onPress={() => startMasterPrompt($)}
        />
        {armed && <Text dimColor>  send your draft to rewrite it</Text>}
      </Box>
    )
    return below ? <Box flexDirection="column">{mine}{below}</Box> : mine
  })
}
