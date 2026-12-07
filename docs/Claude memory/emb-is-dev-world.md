---
name: emb-is-dev-world
description: "Emb is a developer world; risky features (paid random rolls etc.) may be built there, reviewed before the published game"
metadata:
  node_type: memory
  type: project
  originSessionId: 242378c9-e26a-47c1-bae3-0eb02dbeca6c
  modified: 2026-12-02T05:59:42.339Z
---

Owner (2026-12-02): Emb is "just a developer world"; features are reviewed and tested before going into the published full game. High-risk items like paid random rolls are fine to build in Emb without a separate approval gate.

**Why:** owner wants momentum; the real gate is the review before the full game ships.

**How to apply:** build risky systems after design without waiting for sign-off, but keep compliance hooks (odds display, PolicyService gating) in place, and still never publish without an explicit request. See [[embermarch-emb-reboot]].

Owner (2026-12-03): Studio beta features and the newest documented APIs are allowed in Emb, even if not yet live for players ("by the time the game is done it won't be beta anymore"). Note each beta used in the build report so the pre-ship review can check it.
