---
name: always-test-pvp
description: Every Embermarch build/fix must include a two-player PvP playtest
metadata:
  node_type: memory
  type: feedback
  originSessionId: 242378c9-e26a-47c1-bae3-0eb02dbeca6c
  modified: 2026-12-02T03:16:11.793Z
---

Always test PvP for Embermarch changes, not just solo play.

**Why:** owner said "make sure to always test the pvp" (2026-12-02) while the progression build was running.

**How to apply:** every Studio build, fix or review workflow includes a 2-player test via StudioTestService:ExecuteMultiplayerTestAsync (harness in emb_notes/pvp_test_harness.md), checking player-vs-player hits, parry/guard, downed, and that the new feature behaves with two players. See [[embermarch-emb-reboot]].
