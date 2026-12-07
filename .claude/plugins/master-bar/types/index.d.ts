/** A $.clock.now() timestamp in ms; null when unset. */
export type Stamp = number | null

declare module 'claude-code' {
  interface PluginState {
    'master-bar': { lastRequestAt: Stamp; model: string | null; tick: number; rewritingSince: Stamp; fieldOpen: boolean; fieldText: string; fieldPrev: string | null }
  }
}
