"""Tests for the daily automation. Real git repos in temp dirs with a local bare 'remote'.
Run: python3 -m unittest discover -s scripts/daily -p "test_*.py"
"""
import os, shutil, subprocess, sys, tempfile, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import scrub, vault_tests  # noqa: E402

PY = sys.executable
ENV = dict(os.environ, GIT_AUTHOR_NAME="T", GIT_AUTHOR_EMAIL="t@e", GIT_COMMITTER_NAME="T",
           GIT_COMMITTER_EMAIL="t@e", GIT_CONFIG_GLOBAL=os.devnull)


def sh(*args, cwd, check=True):
    r = subprocess.run(args, cwd=cwd, text=True, capture_output=True, env=ENV)
    if check and r.returncode:
        raise AssertionError(f"{args} -> {r.returncode}\n{r.stdout}\n{r.stderr}")
    return r


class Scrub(unittest.TestCase):
    def test_message_drops_trailers_and_prose(self):
        msg = "Fix the hall\n\nClaude found it.\n\nCo-Authored-By: Claude Opus <noreply@anthropic.com>\nClaude-Session: https://claude.ai/code/x\n"
        self.assertEqual(scrub.clean_message(msg), "Fix the hall\n\nThe assistant found it.\n")

    def test_keeps_paths_ids_urls(self):
        t = "Edit CLAUDE.md and .claude/settings.json; see https://claude.ai/x and docs/Claude memory/a.md"
        self.assertEqual(scrub.clean_text(t), t)
        self.assertEqual(scrub.leftover(t), [])

    def test_prose_variants(self):
        self.assertEqual(scrub.clean_text("Claude Code ran. Ask claude, and Claude's notes"),
                         "The coding agent ran. Ask the assistant, and the assistant's notes")

    def test_articles(self):
        self.assertEqual(scrub.clean_text("A Claude Code task, a Claude session, the Claude notes"),
                         "A coding agent task, an assistant session, the assistant notes")

    def test_branch_refs_mapped(self):
        self.assertEqual(scrub.clean_text("Merge branch 'claude/x-1'", {"claude/x-1": "misc/x-1"}), "Merge branch 'misc/x-1'")
        m = {"lore/story-in-claude-md": "lore/story-in-md"}
        self.assertEqual(scrub.clean_text("from lore/story-in-claude-md by Claude", m), "from lore/story-in-md by the assistant")

    def test_hyphenated_identifiers_untouched(self):
        t = "model claude-opus-5 and file my_claude.txt"
        self.assertEqual(scrub.clean_text(t), t)

    def test_clean_is_idempotent(self):
        msg = "Claude did it\n\nCo-Authored-By: Claude <a@b>\n"
        once = scrub.clean_message(msg)
        self.assertEqual(scrub.clean_message(once), once)

    def test_rewritable(self):
        self.assertTrue(scrub.rewritable("docs/Working notes/x.md"))
        for p in ("CLAUDE.md", ".claude/a.md", "docs/lore/bible.md", "src/a.md", "scripts/x.md", "docs/a.txt"):
            self.assertFalse(scrub.rewritable(p), p)


class Names(unittest.TestCase):
    def test_normalize(self):
        cases = {"claude/magical-volta-o6b8ua": "misc/magical-volta-o6b8ua",
                 "lore/story-bible-in-claude-md": "lore/story-bible-in-md",
                 "Feature/Claude--Big_Thing-": "feature/big-thing",
                 "CLAUDE": "misc/unnamed", "fix/claude/": "misc/fix"}
        for old, new in cases.items():
            self.assertEqual(scrub.normalize_branch(old), new, old)
            self.assertEqual(scrub.normalize_branch(new), new)

    def test_collisions_deterministic_and_never_reuse(self):
        branches = ["claude/x", "misc/x", "Claude/X", "main"]
        plan = scrub.plan_names(branches, {"main"})
        self.assertEqual(plan["misc/x"], "misc/x")
        self.assertEqual(plan["main"], "main")
        self.assertEqual(sorted([plan["Claude/X"], plan["claude/x"]]), ["misc/x-2", "misc/x-3"])
        self.assertEqual(len(set(plan.values())), len(plan))
        self.assertEqual(plan, scrub.plan_names(list(reversed(branches)), {"main"}))


class ReleaseFlags(unittest.TestCase):
    def test_checks(self):
        import release_flags
        good = ("DemoConfig.PATHS_OPEN = { sword = true, magic = false }\nDemoConfig.DEV_IDS = { 1 }\n"
                "function DemoConfig.agentQuick(player)\n\treturn RunService:IsStudio() and player.UserId < 0\nend\n")
        self.assertTrue(all(ok for _, ok in release_flags.checks(good)))
        bad = good.replace("magic = false", "magic = true").replace("{ 1 }", "{ 1, 2 }")
        self.assertEqual([ok for _, ok in release_flags.checks(bad)], [False, False, True])


class VaultTests(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        os.makedirs(os.path.join(self.d, "docs"))

    def note(self, body, name="t.md"):
        with open(os.path.join(self.d, "docs", name), "w") as f:
            f.write(body)

    def block(self, **kv):
        return "```vault-test\n" + "".join(f"{k}: {v}\n" for k, v in kv.items()) + "```\n"

    def go(self):
        return vault_tests.run(os.path.join(self.d, "docs"), self.d)

    def test_all_pass(self):
        self.note(self.block(name="a", kind="command", run="true") + self.block(name="b", kind="command", run="echo hi"))
        r = self.go()
        self.assertTrue(r["ok"], r)
        self.assertEqual([x["status"] for x in r["results"]], ["pass", "pass"])

    def test_partial_failure_fails(self):
        self.note(self.block(name="a", kind="command", run="true") + self.block(name="b", kind="command", run="exit 4"))
        r = self.go()
        self.assertFalse(r["ok"])
        self.assertEqual(r["results"][1]["status"], "fail")

    def test_timeout_is_failure_and_kills(self):
        self.note(self.block(name="hang", kind="command", run="sleep 30", timeout="1"))
        r = self.go()
        self.assertFalse(r["ok"])
        self.assertEqual(r["results"][0]["status"], "timeout")
        self.assertLess(r["results"][0]["seconds"], 10)

    def test_studio_cannot_run_is_failure(self):
        self.note(self.block(name="pvp", kind="studio", how="[[harness]]"))
        r = self.go()
        self.assertFalse(r["ok"])
        self.assertEqual(r["results"][0]["status"], "cannot-run")

    def test_bad_block_and_no_tests_and_missing_vault(self):
        self.note(self.block(name="x", kind="weird"))
        self.assertEqual(self.go()["results"][0]["status"], "error")
        self.note("no tests here\n")
        r = self.go()
        self.assertFalse(r["ok"])
        self.assertIn("no vault-test", r["reason"])
        self.assertFalse(vault_tests.run(os.path.join(self.d, "nope"), self.d)["ok"])

    def test_new_note_is_picked_up(self):
        self.note(self.block(name="a", kind="command", run="true"))
        self.assertEqual(len(self.go()["results"]), 1)
        os.makedirs(os.path.join(self.d, "docs", "sub"))
        self.note(self.block(name="b", kind="command", run="true"), name="sub/new.md")
        self.assertEqual(len(self.go()["results"]), 2)


class Sandbox(unittest.TestCase):
    """A bare 'origin' with main, and a clone carrying this folder's scripts."""

    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        self.origin = os.path.join(self.d, "origin.git")
        self.work = os.path.join(self.d, "work")
        sh("git", "init", "-q", "--bare", "-b", "main", self.origin, cwd=self.d)
        sh("git", "clone", "-q", self.origin, self.work, cwd=self.d)
        shutil.copytree(HERE, os.path.join(self.work, "scripts", "daily"), ignore=shutil.ignore_patterns("__pycache__"))
        os.makedirs(os.path.join(self.work, "docs"))
        self.write("docs/tests.md", "```vault-test\nname: ok\nkind: command\nrun: test -f scripts/daily/daily.py\n```\n")
        self.write("game.txt", "line\n")
        sh("git", "checkout", "-q", "-b", "main", cwd=self.work)
        sh("git", "add", "-A", cwd=self.work)
        sh("git", "commit", "-q", "-m", "init", cwd=self.work)
        sh("git", "push", "-q", "-u", "origin", "main", cwd=self.work)
        sh("git", "remote", "set-head", "origin", "main", cwd=self.work)

    def write(self, rel, text):
        p = os.path.join(self.work, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write(text)

    def daily(self, *args, check=True):
        return sh(PY, "scripts/daily/daily.py", *args, "--date", "2030-01-02", cwd=self.work, check=check)

    def improve(self, text="better\n"):
        self.write("game.txt", text)
        sh("git", "commit", "-q", "-am", "Improve the game", cwd=self.work)

    def origin_main(self):
        return sh("git", "rev-parse", "main", cwd=self.origin).stdout.strip()

    def test_pass_merges_into_main(self):
        self.assertEqual(self.daily("start").stdout.strip(), "daily/2030-01-02")
        self.improve()
        r = self.daily("finish")
        self.assertIn("Merged into `main`", r.stdout)
        log = sh("git", "log", "--format=%s", "main", cwd=self.origin).stdout
        self.assertIn("Merge daily/2030-01-02", log)
        self.assertIn("Improve the game", log)

    def test_failure_stays_on_branch_with_reasons(self):
        self.write("docs/more.md", "```vault-test\nname: broken\nkind: command\nrun: exit 2\n```\n")
        sh("git", "add", "-A", cwd=self.work); sh("git", "commit", "-q", "-m", "add failing test", cwd=self.work)
        sh("git", "push", "-q", "origin", "main", cwd=self.work)
        before = self.origin_main()
        self.daily("start"); self.improve()
        r = self.daily("finish", check=False)
        self.assertEqual(r.returncode, 3)
        self.assertEqual(self.origin_main(), before)
        subj = sh("git", "log", "-1", "--format=%B", "daily/2030-01-02", cwd=self.origin).stdout
        self.assertIn("not merged", subj)
        self.assertIn("- broken", subj)
        report = sh("git", "show", "daily/2030-01-02:docs/Working notes/Daily runs/daily-2030-01-02.md", cwd=self.origin).stdout
        self.assertIn("| broken | command | fail |", report)

    def test_conflict_stays_on_branch(self):
        self.daily("start"); self.improve("mine\n")
        other = os.path.join(self.d, "other")
        sh("git", "clone", "-q", self.origin, other, cwd=self.d)
        with open(os.path.join(other, "game.txt"), "w") as f:
            f.write("theirs\n")
        sh("git", "commit", "-q", "-am", "main moved", cwd=other)
        sh("git", "push", "-q", "origin", "main", cwd=other)
        before = self.origin_main()
        r = self.daily("finish", check=False)
        self.assertEqual(r.returncode, 3)
        self.assertIn("conflicts", r.stdout)
        self.assertEqual(self.origin_main(), before)

    def test_existing_name_gets_suffix(self):
        sh("git", "push", "-q", "origin", "main:refs/heads/daily/2030-01-02", cwd=self.work)
        self.assertEqual(self.daily("start").stdout.strip(), "daily/2030-01-02-2")

    def test_branch_cleanup_renames_rewrites_backs_up_and_is_idempotent(self):
        sh("git", "checkout", "-q", "-b", "claude/fix-hall", cwd=self.work)
        self.write("docs/note.md", "Claude wrote this. See CLAUDE.md.\n")
        sh("git", "add", "-A", cwd=self.work)
        sh("git", "commit", "-q", "-m", "Fix the hall\n\nClaude found it.\n\nCo-Authored-By: Claude <x@y>", cwd=self.work)
        sh("git", "push", "-q", "origin", "claude/fix-hall", cwd=self.work)
        sh("git", "push", "-q", "origin", "main:refs/heads/lore/in-claude-md", cwd=self.work)
        old = sh("git", "rev-parse", "claude/fix-hall", cwd=self.origin).stdout.strip()
        main_before = self.origin_main()
        cmd = [PY, "scripts/daily/branch_cleanup.py", "--remote", self.origin, "--date", "2030-01-02"]
        first = sh(*cmd, cwd=self.work).stdout
        heads = sh("git", "for-each-ref", "--format=%(refname)", "refs/heads", cwd=self.origin).stdout.split()
        self.assertEqual(sorted(heads), ["refs/heads/lore/in-md", "refs/heads/main", "refs/heads/misc/fix-hall"])
        self.assertEqual(self.origin_main(), main_before)
        self.assertEqual(sh("git", "rev-parse", "backup/2030-01-02/claude/fix-hall", cwd=self.origin).stdout.strip(), old)
        msg = sh("git", "log", "-1", "--format=%B", "misc/fix-hall", cwd=self.origin).stdout
        self.assertEqual(msg.strip(), "Fix the hall\n\nThe assistant found it.")
        note = sh("git", "show", "misc/fix-hall:docs/note.md", cwd=self.origin).stdout
        self.assertEqual(note, "The assistant wrote this. See CLAUDE.md.\n")
        self.assertIn("`claude/fix-hall` → `misc/fix-hall`", first)
        refs = lambda: sh("git", "for-each-ref", "--format=%(refname) %(objectname)", cwd=self.origin).stdout
        after_first = refs()
        second = sh(*cmd, cwd=self.work).stdout
        self.assertIn("## Renamed\n- none", second)
        self.assertIn("## Rewritten\n- none", second)
        self.assertEqual(refs(), after_first)


if __name__ == "__main__":
    unittest.main()
