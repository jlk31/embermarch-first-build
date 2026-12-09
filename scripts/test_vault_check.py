"""Tests for scripts/vault_check.py. Run: python3 -m unittest scripts/test_vault_check.py -v"""

import contextlib
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import vault_check  # noqa: E402

GOOD_FRONT = "---\ntags: [system]\naliases: []\n---\n"
GUARD_MESSAGE = "vault_check: pass the folder that contains 'Vault (Obsidian)' (usually docs)"


def note(stem, body="", tags="[system]"):
    return f"---\ntags: {tags}\naliases: [{stem}]\n---\n# {stem}\n\n{body}\n"


HOME_ONLY = {"Vault (Obsidian)/Home.md": note("Home")}


def clean_va(extra=None):
    """A vault folder that passes every check: Home links to Note."""
    files = {
        "Vault (Obsidian)/Home.md": note("Home", "[[Note]]"),
        "Vault (Obsidian)/Note.md": note("Note", "Back to [[Home]]."),
    }
    files.update(extra or {})
    return files


def _write(root, files):
    for rel, content in files.items():
        path = root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, bytes):
            path.write_bytes(content)
        else:
            path.write_text(content, encoding="utf-8")


def run_streams(files=None, argv=None, guard=True, subdir=""):
    """Write files into a temp folder, run main, return (exit code, stdout, stderr).

    The folder checked is root/subdir unless argv is given. With guard=True, a bare
    Home.md is added when no note sits under Vault (Obsidian)/, so the root guard
    passes and the tests can use bare file names. Pass guard=False to test the guard.
    """
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        files = dict(files or {})
        if guard and not any(rel.startswith("Vault (Obsidian)/") for rel in files):
            files.update(HOME_ONLY)
        _write(root, files)
        args = argv if argv is not None else [str(root / subdir)]
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = vault_check.main(args)
        return code, out.getvalue(), err.getvalue()


def run(files=None, argv=None, guard=True):
    """Like run_streams, but returns (exit code, stdout and stderr text)."""
    code, out, err = run_streams(files, argv, guard)
    return code, out + err


class CleanVault(unittest.TestCase):
    def test_clean_minimal_vault_passes(self):
        code, out = run(clean_va())
        self.assertEqual(code, 0, out)
        self.assertIn("vault_check: 0 problem(s) in 0 note(s), 2 notes checked", out)

    def test_block_list_tags_and_aliases_accepted(self):
        files = clean_va({"Vault (Obsidian)/Note.md": "---\ntags:\n  - system\naliases:\n  - Note alias\n---\n# Note\n[[Home]]\n"})
        code, out = run(files)
        self.assertEqual(code, 0, out)


class RootGuardTests(unittest.TestCase):
    def test_folder_named_vault_is_refused(self):
        code, out, err = run_streams({"Vault (Obsidian)/Home.md": note("Home")}, guard=False, subdir="Vault (Obsidian)")
        self.assertEqual(code, 2)
        self.assertEqual(err, GUARD_MESSAGE + "\n")
        self.assertEqual(out, "")

    def test_folder_without_vault_notes_is_refused(self):
        code, out, err = run_streams({"Other/A.md": note("A")}, guard=False)
        self.assertEqual(code, 2)
        self.assertEqual(err, GUARD_MESSAGE + "\n")

    def test_empty_folder_is_refused(self):
        code, out, err = run_streams({}, guard=False)
        self.assertEqual(code, 2)
        self.assertIn("pass the folder that contains", err)

    def test_folder_containing_vault_passes(self):
        code, out, err = run_streams(clean_va(), guard=False)
        self.assertEqual(code, 0, out + err)
        self.assertEqual(err, "")

    def test_home_only_vault_passes(self):
        code, out = run({}, guard=True)
        self.assertEqual(code, 0, out)
        self.assertIn("vault_check: 0 problem(s) in 0 note(s), 1 notes checked", out)


class WikilinkTests(unittest.TestCase):
    def test_broken_wikilink(self):
        code, out = run({"A.md": "see [[Missing]]\n"})
        self.assertEqual(code, 1)
        self.assertIn("A.md:1: broken link [[Missing]]", out)
        self.assertIn("vault_check: 1 problem(s) in 1 note(s), 2 notes checked", out)

    def test_alias_form_resolves(self):
        code, out = run({"A.md": "[[B|shown]]\n", "B.md": "x\n"})
        self.assertEqual(code, 0, out)

    def test_path_form_resolves(self):
        code, out = run({"A.md": "[[Sub/Note]]\n", "Sub/Note.md": "x\n"})
        self.assertEqual(code, 0, out)

    def test_case_insensitive_resolution(self):
        code, out = run({"A.md": "[[note]]\n", "Note.md": "x\n"})
        self.assertEqual(code, 0, out)

    def test_embed_attachment_resolves(self):
        code, out = run({"A.md": "![[img.png]]\n", "img.png": b"\x89PNG"})
        self.assertEqual(code, 0, out)

    def test_embed_missing_attachment_fails(self):
        code, out = run({"A.md": "![[gone.png]]\n"})
        self.assertEqual(code, 1)
        self.assertIn("broken link ![[gone.png]]", out)

    def test_ambiguous_bare_link(self):
        code, out = run({"One/Dup.md": "x\n", "Two/Dup.md": "x\n", "A.md": "[[Dup]]\n"})
        self.assertEqual(code, 1)
        self.assertIn("A.md:1: ambiguous link [[Dup]]", out)

    def test_present_heading_anchor_passes(self):
        code, out = run({"A.md": "[[B#intro]]\n", "B.md": "# B\n\n## Intro\n"})
        self.assertEqual(code, 0, out)

    def test_missing_heading_anchor(self):
        code, out = run({"A.md": "[[B#Missing]]\n", "B.md": "# B\n\n## Intro\n"})
        self.assertEqual(code, 1)
        self.assertIn("A.md:1: missing heading [[B#Missing]]", out)

    def test_nested_anchor_resolves_on_last_part(self):
        code, out = run({"A.md": "[[B#Intro#Detail]]\n", "B.md": "# B\n\n## Detail\n"})
        self.assertEqual(code, 0, out)

    def test_nested_anchor_missing_last_part_fails(self):
        code, out = run({"A.md": "[[B#Intro#Detail]]\n", "B.md": "# B\n\n## Intro\n"})
        self.assertEqual(code, 1)
        self.assertIn("A.md:1: missing heading [[B#Intro#Detail]]", out)

    def test_block_reference_is_not_checked_for_heading(self):
        code, out = run({"A.md": "[[B#^abc123]]\n", "B.md": "# B\n"})
        self.assertEqual(code, 0, out)

    def test_self_heading_link(self):
        code, out = run({"A.md": "# A\n\n## Here\n\n[[#Here]]\n"})
        self.assertEqual(code, 0, out)

    def test_self_heading_link_missing(self):
        code, out = run({"A.md": "# A\n\n[[#Nope]]\n"})
        self.assertEqual(code, 1)
        self.assertIn("missing heading [[#Nope]]", out)

    def test_links_in_code_are_ignored(self):
        body = "```\n[[Missing]]\n```\n\nInline `[[Gone]]` too.\n"
        code, out = run({"A.md": body})
        self.assertEqual(code, 0, out)


class MarkdownLinkTests(unittest.TestCase):
    def test_good_relative_link_with_encoded_space(self):
        code, out = run({"A.md": "[ok](Sub%20Dir/Target%20Note.md)\n", "Sub Dir/Target Note.md": "x\n"})
        self.assertEqual(code, 0, out)

    def test_broken_relative_link(self):
        code, out = run({"A.md": "[bad](Nope%20x.md)\n"})
        self.assertEqual(code, 1)
        self.assertIn("A.md:1: broken markdown link (Nope%20x.md)", out)


class FrontmatterAndHeadingTests(unittest.TestCase):
    def test_missing_frontmatter(self):
        code, out = run({"Vault (Obsidian)/Home.md": "# Home\n"})
        self.assertEqual(code, 1)
        self.assertIn("Vault (Obsidian)/Home.md:1: missing frontmatter", out)

    def test_missing_tags(self):
        files = clean_va({"Vault (Obsidian)/Note.md": "---\naliases: [Note]\n---\n# Note\n[[Home]]\n"})
        code, out = run(files)
        self.assertEqual(code, 1)
        self.assertIn("Note.md:1: frontmatter: missing tags", out)

    def test_empty_tags(self):
        files = clean_va({"Vault (Obsidian)/Note.md": "---\ntags: []\naliases: [Note]\n---\n# Note\n[[Home]]\n"})
        code, out = run(files)
        self.assertIn("Note.md:1: frontmatter: tags empty", out)

    def test_missing_aliases(self):
        files = clean_va({"Vault (Obsidian)/Note.md": "---\ntags: [system]\n---\n# Note\n[[Home]]\n"})
        code, out = run(files)
        self.assertIn("Note.md:1: frontmatter: missing aliases", out)

    def test_empty_aliases(self):
        files = clean_va({"Vault (Obsidian)/Note.md": "---\ntags: [system]\naliases: []\n---\n# Note\n[[Home]]\n"})
        code, out = run(files)
        self.assertEqual(code, 1)
        self.assertIn("Note.md:1: frontmatter: aliases empty", out)

    def test_empty_block_aliases(self):
        files = clean_va({"Vault (Obsidian)/Note.md": "---\ntags: [system]\naliases:\n---\n# Note\n[[Home]]\n"})
        code, out = run(files)
        self.assertIn("Note.md:1: frontmatter: aliases empty", out)

    def test_aliases_outside_vault_folder_not_required(self):
        code, out = run({"Plain.md": "---\ntags: [x]\n---\n# Plain\n"})
        self.assertNotIn("aliases", out)

    def test_h1_mismatch(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Other", "[[Home]]")})
        code, out = run(files)
        self.assertIn('Note.md:5: H1 "Other" does not match filename "Note"', out)

    def test_local_path_reported(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Note", "Lives at C:\\Users\\x now.")})
        code, out = run(files)
        self.assertEqual(code, 1)
        self.assertIn("Note.md:7: local path: C:\\", out)

    def test_local_path_outside_vault_folder_not_reported(self):
        code, out = run({"Working notes/x.md": "Lives at C:\\Users\\x now.\n"})
        self.assertEqual(code, 0, out)

    def test_home_may_have_title_h1(self):
        files = clean_va({"Vault (Obsidian)/Home.md": note("Embermarch", "[[Note]]")})
        code, out = run(files)
        self.assertEqual(code, 0, out)

    def test_other_note_with_wrong_h1_fails(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Other", "[[Home]]")})
        code, out = run(files)
        self.assertIn('H1 "Other" does not match filename "Note"', out)

    def test_url_is_not_a_local_path(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Note", "See https://example.com/x [[Home]]")})
        code, out = run(files)
        self.assertEqual(code, 0, out)


class NumberTests(unittest.TestCase):
    def test_eight_digit_id_flagged(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Note", "Ticket 20261207 is open. [[Home]]")})
        code, out = run(files)
        self.assertEqual(code, 1)
        self.assertIn("Note.md:7: possible id: 20261207", out)

    def test_short_numbers_and_dates_pass(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Note", "Seen 2026-12-07, id 1234567. [[Home]]")})
        code, out = run(files)
        self.assertEqual(code, 0, out)

    def test_line_number_reference_flagged(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Note", "Fixed on line 42 and lines ~12. [[Home]]")})
        code, out = run(files)
        self.assertEqual(code, 1)
        self.assertIn("line numbers are not allowed: line 42", out)
        self.assertIn("line numbers are not allowed: lines ~12", out)

    def test_around_line_flagged(self):
        files = clean_va({"Vault (Obsidian)/Note.md": note("Note", "Bug around line 40. [[Home]]")})
        code, out = run(files)
        self.assertIn("line numbers are not allowed: around line 40", out)

    def test_numbers_in_fenced_code_pass(self):
        body = "```\nsee line 42\nid 20261207\n```\n\n[[Home]]"
        code, out = run(clean_va({"Vault (Obsidian)/Note.md": note("Note", body)}))
        self.assertEqual(code, 0, out)

    def test_numbers_outside_vault_folder_not_checked(self):
        code, out = run({"Working notes/x.md": "id 20261207 on line 4\n"})
        self.assertEqual(code, 0, out)


class ReachabilityTests(unittest.TestCase):
    def test_orphan_note(self):
        code, out = run(clean_va({"Vault (Obsidian)/Lonely.md": note("Lonely")}))
        self.assertEqual(code, 1)
        self.assertIn("Vault (Obsidian)/Lonely.md:1: orphan: not reachable from Home", out)

    def test_note_linking_only_to_home_is_orphan(self):
        # Nothing links to Lonely, so nobody can reach it from the hub.
        code, out = run(clean_va({"Vault (Obsidian)/Lonely.md": note("Lonely", "[[Home]]")}))
        self.assertEqual(code, 1)
        self.assertIn("Vault (Obsidian)/Lonely.md:1: orphan: not reachable from Home", out)

    def test_chain_outward_from_home_is_reachable(self):
        files = {
            "Vault (Obsidian)/Home.md": note("Home", "[[A]]"),
            "Vault (Obsidian)/A.md": note("A", "[[B]]"),
            "Vault (Obsidian)/B.md": note("B", "[[Home]]"),
        }
        code, out = run(files)
        self.assertEqual(code, 0, out)

    def test_missing_home(self):
        code, out = run({"Vault (Obsidian)/Note.md": note("Note")})
        self.assertEqual(code, 1)
        self.assertIn("missing Home.md", out)


class SystemsTests(unittest.TestCase):
    SECTIONS = (
        "## What it is\n\n## Controls\n\n## How it works\n\n"
        "## Status\n\n- Checked against the code on `main`: 2026-12-07\n\n"
        "## Open questions\n"
    )

    def systems(self, body):
        return {
            "Vault (Obsidian)/Home.md": note("Home", "[[Thing]]"),
            "Vault (Obsidian)/Systems/Thing.md": note("Thing", body + "See also: [[Home]]"),
        }

    def test_complete_system_note_passes(self):
        code, out = run(self.systems(self.SECTIONS))
        self.assertEqual(code, 0, out)

    def test_missing_section(self):
        body = "## What it is\n\n## Controls\n\n## How it works\n\n## Status\n"
        code, out = run(self.systems(body))
        self.assertEqual(code, 1)
        self.assertIn('missing section "## Open questions"', out)

    def test_sections_out_of_order(self):
        body = "## What it is\n\n## Controls\n\n## How it works\n\n## Open questions\n\n## Status\n"
        code, out = run(self.systems(body))
        self.assertEqual(code, 1)
        # Open questions sits before Status, which the rule requires to come first.
        self.assertIn('Thing.md:13: section out of order "## Open questions"', out)

    def test_why_between_how_and_status_passes(self):
        body = self.SECTIONS.replace("## Status", "## Why\n\nBecause.\n\n## Status")
        code, out = run(self.systems(body))
        self.assertEqual(code, 0, out)

    def test_why_after_status_is_out_of_order(self):
        body = self.SECTIONS.replace("## Open questions", "## Why\n\nLate.\n\n## Open questions")
        code, out = run(self.systems(body))
        self.assertEqual(code, 1)
        # The order check flags the section that breaks the sequence: Status comes before Why.
        self.assertIn('section out of order "## Status"', out)

    def test_status_first_bullet_checked_passes(self):
        body = self.SECTIONS.replace("- Checked against the code on `main`: 2026-12-07", "- Checked against the code on `main`: 2026-12-07\n- Other note")
        code, out = run(self.systems(body))
        self.assertEqual(code, 0, out)

    def test_status_first_bullet_wrong_fails(self):
        body = self.SECTIONS.replace("- Checked against the code on `main`: 2026-12-07", "- Looked at it once")
        code, out = run(self.systems(body))
        self.assertEqual(code, 1)
        self.assertIn('Thing.md:15: Status: first bullet must start with "- Checked against the code on `main`"', out)

    def test_status_without_bullet_fails(self):
        body = self.SECTIONS.replace("- Checked against the code on `main`: 2026-12-07\n\n", "")
        code, out = run(self.systems(body))
        self.assertIn("Status: first bullet must start with", out)

    def test_see_also_last_line_passes(self):
        code, out = run(self.systems(self.SECTIONS))
        self.assertNotIn("See also", out)

    def test_see_also_missing_fails(self):
        files = self.systems(self.SECTIONS)
        files["Vault (Obsidian)/Systems/Thing.md"] = note("Thing", self.SECTIONS + "[[Home]]\n\n\n")
        code, out = run(files)
        self.assertEqual(code, 1)
        self.assertIn('last non-empty line must start with "See also:"', out)


class ResearchTests(unittest.TestCase):
    def test_missing_research_tag(self):
        files = clean_va({"Vault (Obsidian)/Research/Study.md": note("Study", "## Sources\n[[Home]]", "[notes]")})
        code, out = run(files)
        self.assertIn("Study.md:1: research: missing tag research", out)

    def test_missing_sources(self):
        files = clean_va({"Vault (Obsidian)/Research/Study.md": note("Study", "[[Home]]", "[research]")})
        code, out = run(files)
        self.assertIn("Study.md:1: research: missing ## Sources", out)


class ArgumentAndScopeTests(unittest.TestCase):
    def test_nonexistent_dir_exits_2(self):
        with tempfile.TemporaryDirectory() as tmp:
            code, _ = run(argv=[os.path.join(tmp, "nope")])
        self.assertEqual(code, 2)

    def test_summary_counts_checked_notes(self):
        code, out = run({"A.md": "[[Missing]]\n"})
        self.assertIn("vault_check: 1 problem(s) in 1 note(s), 2 notes checked", out)

    def test_undecodable_file_reported_and_skipped(self):
        code, out = run({"Bad.md": b"\xff\xfe not utf-8 [[Missing]]\n"})
        self.assertEqual(code, 1)
        self.assertIn("Bad.md:1: cannot decode as UTF-8", out)
        self.assertNotIn("broken link", out)
        self.assertIn("vault_check: 1 problem(s) in 1 note(s), 1 notes checked", out)

    def test_obsidian_and_trash_folders_are_skipped(self):
        code, out = run({".obsidian/x.md": "[[Missing]]\n", ".trash/y.md": "[[Missing]]\n"})
        self.assertEqual(code, 0, out)


if __name__ == "__main__":
    unittest.main()
