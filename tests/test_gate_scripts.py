"""Stdlib unittest suite for the commit and pull request gate scripts.

Covers the pure functions of the scripts that decide commit identity and PR
title and description checks, with no network or repository effects.
"""

import importlib.util
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / ".github" / "scripts"
GUARD = ROOT / ".credit-guard"


def load(name, directory):
    spec = importlib.util.spec_from_file_location(name, directory / (name + ".py"))
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


# strict_guard imports publication_gate as proven, so the guard directory
# must be importable before it loads.
sys.path.insert(0, str(GUARD))
check_pr_title = load("check_pr_title", SCRIPTS)
check_pr_description = load("check_pr_description", SCRIPTS)
identity_check = load("identity_check", SCRIPTS)
publication_gate = load("publication_gate", GUARD)
strict_guard = load("strict_guard", GUARD)

IDENT = identity_check.REQUIRED_HEADER.rstrip()
TREE = "1" * 40
PARENT = "2" * 40

TEMPLATE = """## What this changes

<!-- say what changes -->

## Class

- [ ] **Bug Fix:** a fix
- [ ] **No Class Needed:** docs only

## Review questions

- **Behavior:** behavior prompt
- **Protection:** protection prompt
- **Gates:** gates prompt
- **Description:** description prompt
"""

VALID_BODY = """## What this changes

Fixes the wall kick at the left wall.

## Class

- [x] **Bug Fix:** a fix
- [ ] **No Class Needed:** docs only

## Review questions

- **Behavior:** rotation now kicks right
- **Protection:** no check removed
- **Gates:** all gates still run
- **Description:** this description
"""


def raw_commit(author=IDENT, committer=IDENT, message="Fix the thing\n", extra=""):
    lines = [f"tree {TREE}", f"parent {PARENT}"]
    lines.append(f"author {author} 1735689600 -0800" if author else "")
    lines.append(f"committer {committer} 1735689600 -0800" if committer else "")
    header = "\n".join(line for line in lines if line)
    return (header + extra + "\n\n" + message).encode("utf-8")


class TitleCheckTests(unittest.TestCase):
    def test_plain_title_passes(self):
        self.assertEqual(check_pr_title.check("Fix the wall kick"), [])

    def test_leading_tag_fails(self):
        errors = check_pr_title.check("[CI] Fix the wall kick")
        self.assertEqual(len(errors), 1)
        self.assertIn("bracketed tag", errors[0])

    def test_empty_leading_tag_fails(self):
        self.assertTrue(check_pr_title.check("[] Fix the wall kick"))

    def test_brackets_later_in_title_pass(self):
        self.assertEqual(check_pr_title.check("Fix the wall kick [sic]"), [])


class DescriptionCheckTests(unittest.TestCase):
    def check(self, body, template=TEMPLATE):
        return check_pr_description.check(body, [], template)

    def test_valid_body_passes(self):
        self.assertEqual(self.check(VALID_BODY), [])

    def test_unclosed_comment_fails(self):
        self.assertTrue(self.check(VALID_BODY + "\n<!-- open"))

    def test_code_fence_fails(self):
        body = VALID_BODY.replace("Fixes the wall kick at the left wall.", "Fixes it.\n\n```\nx\n```")
        self.assertTrue(self.check(body))

    def test_indented_code_fails(self):
        body = VALID_BODY + "\n    indented code"
        self.assertTrue(self.check(body))

    def test_html_element_fails(self):
        self.assertTrue(self.check(VALID_BODY + "\n<br>"))

    def test_nested_heading_fails(self):
        self.assertTrue(self.check(VALID_BODY + "\n### Too deep\n"))

    def test_missing_section_fails(self):
        body = VALID_BODY.replace("## Class", "## Klass")
        self.assertTrue(self.check(body))

    def test_empty_what_this_changes_fails(self):
        body = VALID_BODY.replace("Fixes the wall kick at the left wall.\n", "")
        self.assertTrue(self.check(body))

    def test_unrecognized_class_fails(self):
        body = VALID_BODY.replace("**Bug Fix:**", "**Big Fix:**")
        self.assertTrue(self.check(body))

    def test_repeated_class_fails(self):
        body = VALID_BODY.replace(
            "- [ ] **No Class Needed:** docs only", "- [x] **Bug Fix:** a fix"
        )
        self.assertTrue(self.check(body))

    def test_no_class_needed_cannot_combine(self):
        body = VALID_BODY.replace(
            "- [ ] **No Class Needed:** docs only", "- [x] **No Class Needed:** docs only"
        )
        self.assertTrue(self.check(body))

    def test_prompt_left_as_answer_fails(self):
        body = VALID_BODY.replace("rotation now kicks right", "behavior prompt")
        self.assertTrue(self.check(body))

    def test_missing_answer_fails(self):
        body = VALID_BODY.replace("- **Gates:** all gates still run\n", "")
        self.assertTrue(self.check(body))


class IdentityCheckTests(unittest.TestCase):
    SHA = "a" * 40

    def problems(self, raw):
        if isinstance(raw, bytes):
            raw = raw.decode("utf-8")
        return identity_check.check_commit(self.SHA, raw)

    def test_correct_identity_passes(self):
        self.assertEqual(self.problems(raw_commit()), [])

    def test_wrong_author_fails(self):
        problems = self.problems(raw_commit(author="Someone Else <else@example.com>"))
        self.assertEqual([p[1] for p in problems], ["author"])

    def test_wrong_committer_fails(self):
        problems = self.problems(raw_commit(committer="Someone Else <else@example.com>"))
        self.assertEqual([p[1] for p in problems], ["committer"])

    def test_duplicate_author_fails(self):
        raw = raw_commit().decode("utf-8").replace(
            "\ncommitter", f"\nauthor {IDENT} 1735689600 -0800\ncommitter"
        )
        problems = self.problems(raw)
        self.assertEqual([p[1] for p in problems], ["author"])

    def test_trailing_garbage_after_timezone_fails(self):
        raw = raw_commit().decode("utf-8").replace(
            f"author {IDENT} 1735689600 -0800",
            f"author {IDENT} 1735689600 -0800 trailing",
        )
        problems = self.problems(raw)
        self.assertEqual([p[1] for p in problems], ["author"])

    def test_agent_origin_marker_fails(self):
        problems = self.problems(raw_commit(message="Fix\n\nCo-authored-by: claude\n"))
        self.assertEqual([p[1] for p in problems], ["message"])

    def test_plain_message_passes(self):
        self.assertEqual(self.problems(raw_commit(message="Fix the wall kick\n")), [])


class PublicationGateTests(unittest.TestCase):
    def test_oid_matches_git_empty_blob(self):
        obj = publication_gate.Object(kind="blob", raw=b"")
        self.assertEqual(publication_gate.oid(obj), "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391")

    def test_oid_rejects_unknown_kind(self):
        with self.assertRaises(publication_gate.StopForReview):
            publication_gate.oid(publication_gate.Object(kind="tag", raw=b""))

    def test_full_message_accepts_plain_text(self):
        publication_gate.full_message(b"Fix the wall kick\n")

    def test_full_message_rejects_credit_marker(self):
        with self.assertRaises(publication_gate.StopForReview):
            publication_gate.full_message(b"Fix\n\nCo-authored-by: someone\n")

    def test_full_message_rejects_unknown_field(self):
        with self.assertRaises(publication_gate.StopForReview):
            publication_gate.full_message(b"Fix\n\nX-custom-field: value\n")

    def test_full_message_rejects_empty(self):
        with self.assertRaises(publication_gate.StopForReview):
            publication_gate.full_message(b"  \n")


class StrictGuardTests(unittest.TestCase):
    def test_valid_commit_returns_parents(self):
        parents = strict_guard.parse_commit(raw_commit())
        self.assertEqual(parents, (PARENT,))

    def test_wrong_identity_fails(self):
        with self.assertRaises(strict_guard.Failed):
            strict_guard.parse_commit(raw_commit(author="Someone Else <else@example.com>"))

    def test_bad_timezone_fails(self):
        raw = raw_commit().replace(b"1735689600 -0800", b"1735689600 -2460", 1)
        with self.assertRaises(strict_guard.Failed):
            strict_guard.parse_commit(raw)

    def test_missing_tree_fails(self):
        raw = raw_commit().replace(f"tree {TREE}\n".encode(), b"", 1)
        with self.assertRaises(strict_guard.Failed):
            strict_guard.parse_commit(raw)

    def test_duplicate_author_fails(self):
        raw = raw_commit().replace(
            b"\ncommitter", f"\nauthor {IDENT} 1735689600 -0800".encode() + b"\ncommitter", 1
        )
        with self.assertRaises(strict_guard.Failed):
            strict_guard.parse_commit(raw)

    def test_unknown_header_fails(self):
        raw = raw_commit().replace(b"\n\n", b"\nextra-header value\n\n", 1)
        with self.assertRaises(strict_guard.Failed):
            strict_guard.parse_commit(raw)

    def test_credit_marker_in_message_fails(self):
        with self.assertRaises(strict_guard.Failed):
            strict_guard.parse_commit(raw_commit(message="Fix\n\nCo-authored-by: someone\n"))


if __name__ == "__main__":
    unittest.main()
