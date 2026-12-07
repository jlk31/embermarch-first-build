import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register, SessionRateLimit } from 'claude-code'

const lastRequestAt = atom({ plugin: 'master-bar', key: 'lastRequestAt' } as const, null)
const model = atom({ plugin: 'master-bar', key: 'model' } as const, null)
const tick = atom({ plugin: 'master-bar', key: 'tick' } as const, 0)
// When a Master prompt rewrite started; null when none runs. Replaces the old boolean
// `isRewriting` key, which a cut-off press could leave stuck at true: new code never reads it.
const rewritingSince = atom({ plugin: 'master-bar', key: 'rewritingSince' } as const, null)
// The bar's own draft field, for sessions whose prompt box the engine cannot reach (a cloud
// session shown in an app): whether it is open, what it holds, and the text before the last rewrite.
const fieldOpen = atom({ plugin: 'master-bar', key: 'fieldOpen' } as const, false)
const fieldText = atom({ plugin: 'master-bar', key: 'fieldText' } as const, '')
const fieldPrev = atom({ plugin: 'master-bar', key: 'fieldPrev' } as const, null)

// The cache stays warm for an hour after the last main-thread request.
export const CACHE_TTL_MS = 60 * 60 * 1000

// A rewrite is abandoned after this long, so the model call is bounded below it.
export const REWRITE_TIMEOUT_MS = 180_000
// The reply's cap. A reply that reaches it was cut off, and a cut-off rewrite never replaces a draft.
export const REWRITE_MAX_TOKENS = 8000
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

// How a finished rewrite goes back into the prompt box: over the draft it came from, after an
// empty box, and never over a different draft the person typed meanwhile.
export const fillMode = (current: string, draft: string): 'replace' | 'append' | null =>
  current === draft ? 'replace' : current.trim() === '' ? 'append' : null

export const asText = (v: unknown) => (typeof v === 'string' ? v : '')

async function handBack($: EngineInterface, text: string, why: string) {
  const copied = await $.ui.copy({ text }).catch(() => undefined)
  $.ui.toast(copied?.isCopied ? `${why}: the rewrite is on your clipboard` : `${why}; the rewrite could not be copied either`)
}

// The one rewrite both targets share: one model call, no chat turn, no history. Resolves the
// rewrite, or null after telling the person why there is none; the draft is never touched here.
async function requestRewrite($: EngineInterface, draft: string): Promise<string | null> {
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
    return null
  }
  try {
    const m = await read($, model)
    const r = await $.model.complete({
      model: typeof m === 'string' && m !== '' ? m : 'opus',
      system: SYSTEM,
      prompt: `<draft>\n${draft}\n</draft>`,
      maxTokens: REWRITE_MAX_TOKENS,
      timeoutMs: REWRITE_TIMEOUT_MS,
    })
    if (!r.isAnswered) {
      $.ui.toast(r.reason === 'aborted' ? 'Master prompt timed out; your draft is unchanged' : `Master prompt failed (${r.reason}); your draft is unchanged`)
      return null
    }
    if (r.usage.output_tokens >= REWRITE_MAX_TOKENS) {
      $.ui.toast('The rewrite was too long and got cut off; your draft is unchanged')
      return null
    }
    const rewrite = r.text.trim()
    if (rewrite === '') {
      $.ui.toast('Master prompt got an empty reply; your draft is unchanged')
      return null
    }
    return rewrite
  } finally {
    // Only clear our own claim, never a newer one.
    await update($, rewritingSince, since => (since === now ? null : since))
  }
}

// Target 1: the session's own prompt box (the terminal, the desktop app hosting a local session).
async function rewriteBox($: EngineInterface, draft: string) {
  const rewrite = await requestRewrite($, draft)
  if (rewrite === null) return
  const mode = fillMode((await $.prompt.read()).text, draft)
  if (mode === null) {
    await handBack($, rewrite, 'You changed the draft while it was rewriting')
    return
  }
  const filled = await $.prompt.fill({ text: rewrite, mode })
  if (filled.isFilled) $.ui.toast('Master prompt: rewrite is in the prompt box; read it, then send')
  else if (filled.refusal !== 'unanswered') await handBack($, rewrite, 'The prompt box would not take the rewrite')
}

// Target 2: the bar's draft field, where the engine cannot reach the prompt box.
async function rewriteField($: EngineInterface, draft: string) {
  if (draft.trim() === '') {
    $.ui.toast('Type or paste your draft in the field first')
    return
  }
  const rewrite = await requestRewrite($, draft)
  if (rewrite === null) return
  if (asText(await read($, fieldText)) !== draft) {
    await handBack($, rewrite, 'You changed the draft while it was rewriting')
    return
  }
  await update($, fieldPrev, () => draft)
  await update($, fieldText, () => rewrite)
}

async function masterPrompt($: EngineInterface) {
  const { text: draft } = await $.prompt.read()
  if (draft.trim()) return rewriteBox($, draft)
  // Nothing readable in the prompt box: it is empty, or an app holds it out of the engine's reach.
  if (await read($, fieldOpen)) return rewriteField($, asText(await read($, fieldText)))
  await update($, fieldOpen, () => true)
}

// A press dispatch has a 10 s budget; the model call outlives it, so a press only
// starts the work on its own timer dispatch and returns at once.
function startMasterPrompt($: EngineInterface) {
  $.clock.after(0, () => void masterPrompt($).catch(() => $.ui.toast('Master prompt failed; your draft is unchanged')))
}

function startFieldRewrite($: EngineInterface, draft: string) {
  $.clock.after(0, () => void rewriteField($, draft).catch(() => $.ui.toast('Master prompt failed; your draft is unchanged')))
}

function editField($: EngineInterface, text: string) {
  void update($, fieldText, () => text)
}

async function undoField($: EngineInterface) {
  const prev = await read($, fieldPrev)
  if (typeof prev !== 'string') return
  await update($, fieldText, () => prev)
  await update($, fieldPrev, () => null)
}

async function copyField($: EngineInterface) {
  const text = asText(await read($, fieldText))
  if (text.trim() === '') return
  const copied = await $.ui.copy({ text }).catch(() => undefined)
  $.ui.toast(copied?.isCopied ? 'Draft copied' : 'Could not copy the draft')
}

// Sends the field's text as the person's own prompt: the normal send flow, the person's choice.
async function sendField($: EngineInterface) {
  const text = asText(await read($, fieldText))
  if (text.trim() === '') return
  await $.prompt.submit({ text, asUser: true })
  await closeField($)
}

async function closeField($: EngineInterface) {
  await update($, fieldOpen, () => false)
  await update($, fieldText, () => '')
  await update($, fieldPrev, () => null)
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
    const [open, draftText, prev] = await Promise.all([read($, fieldOpen), read($, fieldText), read($, fieldPrev)])
    const rewriting = isBusy(busy, now)
    const ctx = usage.context.percent
    const five = pctOf(usage.rateLimits, 'five_hour')
    const seven = pctOf(usage.rateLimits, 'seven_day')
    const cache = cacheLabel(lastAt, now)
    const { Box, Text, Button, Input } = $.ui.resolve(e)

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
          label={rewriting ? 'Rewriting…' : 'Master prompt'}
          onPress={() => startMasterPrompt($)}
        />
      </Box>
    )
    const text = asText(draftText)
    const field = open === true && (
      <Box flexDirection="column">
        <Input
          key="master-draft"
          rows={Math.max(2, Math.min(6, e.props.maxRows - 3))}
          value={text}
          placeholder="Type or paste your draft here, then Rewrite"
          submitLabel="rewrite"
          autoFocus
          onInput={value => editField($, value)}
          onSubmit={value => startFieldRewrite($, value)}
        />
        <Box flexDirection="row">
          <Button key="master-rewrite" label={rewriting ? 'Rewriting…' : 'Rewrite'} onPress={() => startFieldRewrite($, text)} />
          {typeof prev === 'string' && <Button key="master-undo" label="Undo" onPress={() => undoField($)} />}
          <Button key="master-copy" label="Copy" onPress={() => copyField($)} />
          <Button key="master-send" label="Send" onPress={() => sendField($)} />
          <Button key="master-close" label="Close" onPress={() => closeField($)} />
        </Box>
      </Box>
    )
    const top = field ? <Box flexDirection="column">{mine}{field}</Box> : mine
    return below ? <Box flexDirection="column">{top}{below}</Box> : top
  })
}
