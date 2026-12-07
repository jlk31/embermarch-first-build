# Embermarch docs vault

`docs/` is an Obsidian vault. Clone the repo and open this folder as a vault; links and folders work as-is.

## Open it

1. Clone the repo:
   ```bash
   git clone https://github.com/jlk31/embermarch-first-build.git
   ```
2. In Obsidian: **Open folder as vault** → pick the `docs/` folder inside the clone.
3. Start at `Vault (Obsidian)/Home.md`.

No community plugins are needed: the vault uses core plugins only, so there is nothing to enable or trust. Obsidian may ask whether you trust the vault's author; that is safe to accept.

## What's in it

| Folder | What it is |
| --- | --- |
| `Vault (Obsidian)/` | The collaborator vault: vision, scope, systems, decisions, glossary. Start at `Home.md`. |
| `Claude memory/` | Claude Code's memory notes from the owner's machine (index: `MEMORY.md`). |
| `Working notes/` | Long working files: decisions, unfinished work, the PvP test harness, the contract. |
| `lore/` | The EMBERMARCH story bible. Read-only source of truth; see the root `CLAUDE.md`. |

## Keeping in sync

- **Pull before you edit:** `git pull`.
- **Commit and push when done:** `git add docs && git commit -m "docs: <what changed>" && git push`.
- Rename notes inside Obsidian, not in a file manager: Obsidian then rewrites the links that point to them.
- Optional: the community plugin **Obsidian Git** can pull on open and commit/push on a timer. Install it yourself if you want it; it is not part of the shared config.
- Your window layout (`.obsidian/workspace*.json`), cache and `.trash/` are ignored by `docs/.gitignore`, so they never cause conflicts.
