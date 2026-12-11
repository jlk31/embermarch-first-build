"""Shared rules for the daily branch cleanup: branch-name normalising and removing the
assistant's name from commit messages and prose. Pure functions, stdlib only.

Kept on purpose (owner choice "prose only", 2026-12-11): Claude Code's own config names and
paths (CLAUDE.md, .claude/, .claude-plugin/, scripts/claude-cloud-setup.sh, the "Claude memory"
folder), model ids and URLs, because renaming them breaks the tooling or the link.
"""
import re

WORD = re.compile(r"claude", re.I)

# Tokens that name a file, folder, id or URL; they survive scrubbing unchanged.
KEEP = re.compile(
    r"https?://\S+"
    r"|\S*claude\.(?:ai|com)\S*"
    r"|CLAUDE\.md"
    r"|\.claude[\w./-]*"
    r"|claude-cloud-setup\.sh"
    r"|Claude memory"
    # identifiers: the name joined to other characters by - _ / . (branch names, model ids,
    # file names). Old branch names among them are renamed through the branch map instead.
    r"|[\w./-]*\w[-_./]claude[\w./-]*"
    r"|\bclaude[-_./]\w[\w./-]*",
    re.I,
)

# Whole lines dropped from commit messages: attribution trailers and session links.
TRAILER = re.compile(
    r"^\s*(?:[\w-]+:\s.*claude.*|.*Generated with \[?Claude.*|\S*claude\.(?:ai|com)/\S*\s*)$",
    re.I,
)

PROSE = [
    (re.compile(r"\bClaude Code\b"), "the coding agent"),
    (re.compile(r"\bClaude['’]s\b"), "the assistant's"),
    (re.compile(r"\bclaude\b", re.I), "the assistant"),
]
SENTENCE_START = re.compile(r"(?:^|[.!?]\s+|^[\s>*#-]+|\n[\s>*#-]*)$")


def _prose(segment, before):
    for pattern, repl in PROSE:
        def sub(m, repl=repl):
            head = before + segment[: m.start()]
            return repl[0].upper() + repl[1:] if SENTENCE_START.search(head) else repl
        segment = pattern.sub(sub, segment)
    return segment


def clean_text(text, branch_map=None):
    """Replace the name in prose; keep paths, ids and URLs. branch_map renames claude/* refs."""
    out, pos = [], 0
    for m in KEEP.finditer(text):
        out.append(_prose(text[pos : m.start()], "".join(out)))
        token = m.group(0)
        if branch_map:
            token = branch_map.get(token, token)
        out.append(token)
        pos = m.end()
    out.append(_prose(text[pos:], "".join(out)))
    return "".join(out)


def clean_message(message, branch_map=None):
    lines = [l for l in message.split("\n") if not TRAILER.match(l)]
    text = clean_text("\n".join(lines), branch_map).rstrip()
    return text + "\n" if text else message


def leftover(text):
    """The name still present outside kept tokens (empty when clean)."""
    return WORD.findall(KEEP.sub("", text))


# Files whose content the cleanup may rewrite: Markdown prose only. Never game code, tooling,
# Claude Code config, or the story bible (a byte-identical copy by owner rule).
SKIP_PATHS = re.compile(r"^(?:src/|scripts/|\.github/|\.claude|CLAUDE\.md$|docs/lore/)")


def rewritable(path):
    return path.endswith(".md") and not SKIP_PATHS.match(path)


def normalize_branch(name):
    """claude-free, lowercase kebab, prefix/description. Idempotent."""
    s = WORD.sub("", name).lower()
    s = re.sub(r"[^a-z0-9/]+", "-", s)
    parts = [p.strip("-") for p in s.split("/")]
    parts = [re.sub(r"-{2,}", "-", p) for p in parts if p.strip("-")]
    if not parts:
        return "misc/unnamed"
    if len(parts) == 1:
        parts.insert(0, "misc")
    return "/".join(parts)


def plan_names(branches, keep):
    """Map each branch to its new name. keep: names never renamed (default, protected).
    Collisions get -2, -3 ... in sorted old-name order, so the result is deterministic."""
    plan, taken = {}, set(keep)
    stable = {b for b in branches if b in keep or normalize_branch(b) == b}
    taken |= stable
    for b in sorted(branches):
        if b in stable:
            plan[b] = b
            continue
        base = normalize_branch(b)
        name, n = base, 2
        while name in taken:
            name, n = f"{base}-{n}", n + 1
        taken.add(name)
        plan[b] = name
    return plan
