"""Stdlib unittest suite for the pull request gate scripts.

Covers the pure functions of the scripts that decide the PR title and
description checks, with no network or repository effects.
"""

import importlib.util
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / ".github" / "scripts"


def load(name, directory):
    spec = importlib.util.spec_from_file_location(name, directory / (name + ".py"))
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


check_pr_title = load("check_pr_title", SCRIPTS)
check_pr_description = load("check_pr_description", SCRIPTS)
run_check = load("run_check", SCRIPTS)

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


class DescApi:
    """A GitHub API double for the description adapter: one PR, recorded writes."""

    def __init__(
        self, body="", head="a" * 40, state="open", base="main", changed_files=1
    ):
        self.pr = {
            "number": 7,
            "state": state,
            "body": body,
            "head": {"sha": head},
            "base": {"ref": base, "repo": {"full_name": "acme/repo"}},
            "changed_files": changed_files,
        }
        self.listed_files = changed_files
        self.posts = []

    def __call__(self, method, path, payload=None):
        if method == "POST":
            self.posts.append((path, payload))
            return {}
        if "/pulls?" in path:
            return [self.pr]
        if "/files?" in path:
            return [{"filename": f"file-{i}.md"} for i in range(self.listed_files)]
        return self.pr


class DescriptionAdapter(unittest.TestCase):
    def test_complete_description_posts_success_to_the_head(self):
        api = DescApi(body=VALID_BODY)
        self.assertEqual(run_check.run(api, "acme/repo", 7, TEMPLATE, "a" * 40), [])
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "success"])
        for path, _ in api.posts:
            self.assertEqual(path, "/repos/acme/repo/statuses/" + "a" * 40)

    def test_stale_event_never_certifies_new_head(self):
        api = DescApi(body=VALID_BODY)
        with self.assertRaisesRegex(ValueError, "PR changed during read"):
            run_check.run(api, "acme/repo", 7, TEMPLATE, "e" * 40)
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "error"])
        for path, _ in api.posts:
            self.assertEqual(path, "/repos/acme/repo/statuses/" + "e" * 40)

    def test_untouched_template_posts_failure(self):
        api = DescApi(body=TEMPLATE)
        errors = run_check.run(api, "acme/repo", 7, TEMPLATE, "a" * 40)
        self.assertNotEqual(errors, [])
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "failure"])

    def test_closed_pr_posts_error(self):
        api = DescApi(body=VALID_BODY, state="closed")
        with self.assertRaises(ValueError):
            run_check.run(api, "acme/repo", 7, TEMPLATE, "a" * 40)
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "error"])

    def test_other_base_branch_posts_error(self):
        api = DescApi(body=VALID_BODY, base="dev")
        with self.assertRaises(ValueError):
            run_check.run(api, "acme/repo", 7, TEMPLATE, "a" * 40)
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "error"])

    def test_incomplete_file_list_posts_error(self):
        api = DescApi(body=VALID_BODY, changed_files=2)
        api.listed_files = 1
        with self.assertRaises(ValueError):
            run_check.run(api, "acme/repo", 7, TEMPLATE, "a" * 40)
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "error"])

    def test_recovery_posts_success_to_the_expected_commit(self):
        api = DescApi(body=VALID_BODY)
        self.assertEqual(
            run_check.run(api, "acme/repo", 7, TEMPLATE, "e" * 40, "a" * 40), []
        )
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "success"])
        for path, _ in api.posts:
            self.assertEqual(path, "/repos/acme/repo/statuses/" + "a" * 40)

    def test_recovery_head_mismatch_posts_error_to_the_expected_commit(self):
        api = DescApi(body=VALID_BODY, head="b" * 40)
        with self.assertRaises(ValueError):
            run_check.run(api, "acme/repo", 7, TEMPLATE, "e" * 40, "a" * 40)
        self.assertEqual([p[1]["state"] for p in api.posts], ["pending", "error"])
        for path, _ in api.posts:
            self.assertEqual(path, "/repos/acme/repo/statuses/" + "a" * 40)


if __name__ == "__main__":
    unittest.main()
