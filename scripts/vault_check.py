#!/usr/bin/env python3
"""Check the Obsidian vault in docs/ for broken links and the vault's structure rules.

Usage: python3 scripts/vault_check.py [VAULT_DIR]
"""

import re
import sys
from collections import defaultdict, deque
from pathlib import Path
from urllib.parse import unquote

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_VAULT = REPO_ROOT / "docs"
SKIP_DIRS = {".obsidian", ".trash"}
VAULT_PREFIX = "Vault (Obsidian)/"
HOME = VAULT_PREFIX + "Home.md"
SYSTEMS_PREFIX = VAULT_PREFIX + "Systems/"
RESEARCH_PREFIX = VAULT_PREFIX + "Research/"
SYSTEM_SECTIONS = ["What it is", "Controls", "How it works", "Why", "Status", "Open questions"]
OPTIONAL_SECTIONS = {"Why"}
STATUS_BULLET = "- Checked against the code on `main`"
SEE_ALSO = "See also:"

WIKILINK = re.compile(r"!?\[\[([^\[\]\n]+?)\]\]")
MD_LINK_DEST = re.compile(r"\]\(([^)\s]+)")
INLINE_CODE = re.compile(r"`[^`]*`")
FENCE = re.compile(r"^\s*(`{3,}|~{3,})(.*)$")
HEADING = re.compile(r"^(#{1,6})\s+(.*?)\s*$")
FIELD = re.compile(r"([A-Za-z_][\w-]*):(.*)$")
LIST_ITEM = re.compile(r"\s*-\s+(.*)$")
# The lookbehind stops "https://" from matching as a drive letter.
LOCAL_PATH = re.compile(r"(?<![A-Za-z])[A-Za-z]:[\\/]|/Users/|/home/")
POSSIBLE_ID = re.compile(r"\b\d{8,}\b")
# Case-insensitive so "Line 12" at the start of a sentence is caught too.
LINE_REF = re.compile(r"\blines? ~?\d+|around line \d+", re.IGNORECASE)


def scan_lines(lines, start=0):
    """Yield (line number, text) for lines outside fenced code blocks."""
    fence = None
    for index in range(start, len(lines)):
        match = FENCE.match(lines[index])
        # A backtick line with a backtick after it is inline code, not a fence.
        if match and not (match.group(1)[0] == "`" and "`" in match.group(2)):
            marker = match.group(1)
            if fence is None:
                fence = marker
            elif marker[0] == fence[0] and len(marker) >= len(fence):
                fence = None
            continue
        if fence is None:
            yield index + 1, lines[index]


def headings_in(lines):
    """Return (line number, level, text) for each heading outside code fences."""
    found = []
    for number, text in scan_lines(lines):
        match = HEADING.match(text)
        if match:
            found.append((number, len(match.group(1)), match.group(2)))
    return found


def _clean(value):
    return value.strip().strip("'\"").strip()


def _inline_values(value):
    if value.startswith("[") and value.endswith("]"):
        items = value[1:-1].split(",")
    else:
        items = [value]
    return [v for v in map(_clean, items) if v]


def parse_frontmatter(lines):
    """Return (index of the first body line, fields). fields maps key -> list of values,
    or is None when the note has no frontmatter block."""
    if not lines or lines[0].strip() != "---":
        return 0, None
    end = next((i for i in range(1, len(lines)) if lines[i].strip() == "---"), None)
    if end is None:
        return 0, None
    fields = {}
    key = None
    for line in lines[1:end]:
        field = FIELD.match(line)
        item = LIST_ITEM.match(line)
        if field:
            key = field.group(1)
            fields[key] = _inline_values(field.group(2).strip())
        elif item and key and _clean(item.group(1)):
            fields[key].append(_clean(item.group(1)))
    return end + 1, fields


def _ends_with_path(path, query):
    return path == query or path.endswith("/" + query)


class Vault:
    def __init__(self, root):
        self.root = root
        self.notes = []
        self.attachments = []
        for path in sorted(root.rglob("*")):
            rel_path = path.relative_to(root)
            if not path.is_file() or SKIP_DIRS.intersection(rel_path.parts[:-1]):
                continue
            rel = rel_path.as_posix()
            (self.notes if path.suffix == ".md" else self.attachments).append(rel)
        self.lines = {}
        for rel in self.notes:
            try:
                text = (root / rel).read_bytes().decode("utf-8-sig")
                self.lines[rel] = text.replace("\r\n", "\n").split("\n")
            except UnicodeDecodeError:
                self.lines[rel] = None
        # Resolved wikilink targets per note, used for the reachability check.
        self.links = defaultdict(set)

    def match(self, target):
        """Return (note paths, attachment paths) that a wikilink target can mean."""
        query = target.lower()
        is_md = query.endswith(".md")
        note_query = query[:-3] if is_md else query
        notes = [r for r in self.notes if _ends_with_path(r[:-3].lower(), note_query)]
        if is_md:
            return notes, []
        attachments = [r for r in self.attachments if _ends_with_path(r.lower(), query)]
        return notes, attachments

    def headings(self, rel):
        """Return (level, text) for each heading in a note, or None if it did not decode."""
        lines = self.lines.get(rel)
        if lines is None:
            return None
        return [(level, text) for _, level, text in headings_in(lines)]


def check_wikilinks(vault, rel, lines):
    problems = []
    for number, text in scan_lines(lines):
        for match in WIKILINK.finditer(INLINE_CODE.sub("", text)):
            shown = match.group(0)
            # Obsidian escapes the alias pipe inside tables as \|.
            inner = match.group(1).replace("\\|", "|").split("|", 1)[0]
            target, _, anchor = inner.partition("#")
            # For a nested anchor like [[Note#H1#H2]], only the last part is a heading.
            target, anchor = target.strip(), anchor.rsplit("#", 1)[-1].strip()
            if not target and not anchor:
                continue
            if target:
                notes, attachments = vault.match(target)
                if len(notes) > 1:
                    problems.append((number, f"ambiguous link {shown}"))
                    continue
                if not notes and not attachments:
                    problems.append((number, f"broken link {shown}"))
                    continue
                dest = notes[0] if notes else None
            else:
                dest = rel
            if dest is None:
                continue
            vault.links[rel].add(dest)
            if not anchor or anchor.startswith("^"):
                continue
            headings = vault.headings(dest)
            if headings is not None and anchor.casefold() not in (t.casefold() for _, t in headings):
                problems.append((number, f"missing heading {shown}"))
    return problems


def check_markdown_links(vault, rel, lines):
    problems = []
    folder = (vault.root / rel).parent
    for number, text in scan_lines(lines):
        for match in MD_LINK_DEST.finditer(INLINE_CODE.sub("", text)):
            dest = match.group(1)
            if "://" in dest or dest.startswith(("#", "mailto:")):
                continue
            path = unquote(dest.split("#", 1)[0])
            if path and not (folder / path).exists():
                problems.append((number, f"broken markdown link ({dest})"))
    return problems


def check_local_paths(lines):
    problems = []
    for number, text in enumerate(lines, 1):
        for match in LOCAL_PATH.finditer(text):
            problems.append((number, f"local path: {match.group(0)}"))
    return problems


def check_numbers(lines):
    problems = []
    for number, text in scan_lines(lines):
        for match in POSSIBLE_ID.finditer(text):
            problems.append((number, f"possible id: {match.group(0)}"))
        for match in LINE_REF.finditer(text):
            problems.append((number, f"line numbers are not allowed: {match.group(0)}"))
    return problems


def check_frontmatter(lines):
    _, fields = parse_frontmatter(lines)
    if fields is None:
        return [(1, "missing frontmatter")]
    problems = []
    if "tags" not in fields:
        problems.append((1, "frontmatter: missing tags"))
    elif not fields["tags"]:
        problems.append((1, "frontmatter: tags empty"))
    if "aliases" not in fields:
        problems.append((1, "frontmatter: missing aliases"))
    elif not fields["aliases"]:
        problems.append((1, "frontmatter: aliases empty"))
    return problems


def check_h1(rel, lines):
    stem = Path(rel).stem
    body, _ = parse_frontmatter(lines)
    for number, text in scan_lines(lines, body):
        match = HEADING.match(text)
        if match and len(match.group(1)) == 1:
            if match.group(2) == stem:
                return []
            return [(number, f'H1 "{match.group(2)}" does not match filename "{stem}"')]
    return [(1, "missing H1")]


def _section_matches(text, section):
    if section == "How it works":
        return text.startswith(section)
    return text == section


def check_systems(lines):
    h2 = [(number, text) for number, level, text in headings_in(lines) if level == 2]
    problems = []
    positions = []
    for section in SYSTEM_SECTIONS:
        hit = next((number for number, text in h2 if _section_matches(text, section)), None)
        if hit is None:
            if section not in OPTIONAL_SECTIONS:
                problems.append((1, f'missing section "## {section}"'))
        else:
            positions.append((section, hit))
    last = 0
    for section, number in positions:
        if number < last:
            problems.append((number, f'section out of order "## {section}"'))
        else:
            last = number
    return problems + check_status_bullet(lines) + check_see_also(lines)


def check_status_bullet(lines):
    headings = headings_in(lines)
    index = next((i for i, (_, level, text) in enumerate(headings) if level == 2 and text == "Status"), None)
    if index is None:
        return []
    start = headings[index][0]
    end = headings[index + 1][0] if index + 1 < len(headings) else len(lines) + 1
    number, text = next(
        ((n, t) for n, t in scan_lines(lines) if start < n < end and LIST_ITEM.match(t)),
        (start, ""),
    )
    if not text.strip().startswith(STATUS_BULLET):
        return [(number, f'Status: first bullet must start with "{STATUS_BULLET}"')]
    return []


def check_see_also(lines):
    number, text = next(
        ((n, line.strip()) for n, line in reversed(list(enumerate(lines, 1))) if line.strip()),
        (1, ""),
    )
    if text.startswith(SEE_ALSO):
        return []
    return [(number, f'last non-empty line must start with "{SEE_ALSO}"')]


def check_research(lines):
    _, fields = parse_frontmatter(lines)
    tags = [t.casefold() for t in (fields or {}).get("tags", [])]
    problems = []
    if "research" not in tags:
        problems.append((1, "research: missing tag research"))
    if not any(level == 2 and text == "Sources" for _, level, text in headings_in(lines)):
        problems.append((1, "research: missing ## Sources"))
    return problems


def check_reachability(vault):
    """Return orphan problems for notes under the vault folder, found by walking wikilinks from Home."""
    in_vault = [r for r in vault.notes if r.startswith(VAULT_PREFIX)]
    if not in_vault:
        return {}
    if HOME not in vault.lines:
        return {HOME: [(1, "missing Home.md")]}
    # Only outward links count: a note nobody links to is unreachable from the hub.
    outward = defaultdict(set)
    for source, targets in vault.links.items():
        if source.startswith(VAULT_PREFIX):
            outward[source] = {t for t in targets if t.startswith(VAULT_PREFIX)}
    seen = {HOME}
    queue = deque([HOME])
    while queue:
        for following in outward[queue.popleft()]:
            if following not in seen:
                seen.add(following)
                queue.append(following)
    return {r: [(1, "orphan: not reachable from Home")] for r in in_vault if r not in seen}


def main(argv):
    if len(argv) > 1:
        print("usage: vault_check.py [VAULT_DIR]", file=sys.stderr)
        return 2
    root = Path(argv[0]) if argv else DEFAULT_VAULT
    if not root.is_dir():
        print(f"vault_check: not a directory: {root}", file=sys.stderr)
        return 2

    vault = Vault(root)
    if root.resolve().name == VAULT_PREFIX.rstrip("/") or not any(r.startswith(VAULT_PREFIX) for r in vault.notes):
        print("vault_check: pass the folder that contains 'Vault (Obsidian)' (usually docs)", file=sys.stderr)
        return 2

    problems = defaultdict(list)
    checked = 0
    for rel in vault.notes:
        lines = vault.lines[rel]
        if lines is None:
            problems[rel].append((1, "cannot decode as UTF-8; skipped"))
            continue
        checked += 1
        found = check_wikilinks(vault, rel, lines)
        found += check_markdown_links(vault, rel, lines)
        if rel.startswith(VAULT_PREFIX):
            found += check_frontmatter(lines) + check_local_paths(lines) + check_numbers(lines)
            # Home is the hub; its title H1 is kept by convention, so it is exempt.
            if rel != HOME:
                found += check_h1(rel, lines)
        if rel.startswith(SYSTEMS_PREFIX):
            found += check_systems(lines)
        if rel.startswith(RESEARCH_PREFIX):
            found += check_research(lines)
        problems[rel].extend(found)
    for rel, found in check_reachability(vault).items():
        problems[rel].extend(found)

    for rel in sorted(problems):
        for number, message in sorted(problems[rel]):
            print(f"{rel}:{number}: {message}")
    total = sum(len(found) for found in problems.values())
    notes = sum(1 for found in problems.values() if found)
    print(f"vault_check: {total} problem(s) in {notes} note(s), {checked} notes checked")
    return 0 if total == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
