"""Run: python3 jira_text_test.py. Each WIKI is what jira-cli 1.7.0 stored for its SOURCE."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
sys.dont_write_bytecode = True
from jira_text import differs, spaced, split  # noqa: E402


class JoinedBlocks(unittest.TestCase):
    def assert_split(self, source, wiki, want):
        self.assertTrue(differs(source, wiki), "the joined text reads as different")
        self.assertEqual(split(source, wiki), want)
        self.assertEqual(differs(source, want), [])

    def test_a_heading_joined_to_the_paragraph_above_it_is_split(self):
        self.assert_split("Plan (v2).\n\n## Deployment 3: x\n\ntext\n", "Plan \\(v2\\).h2. Deployment 3: x\ntext\n\n", "Plan \\(v2\\).\n\nh2. Deployment 3: x\ntext\n\n")

    def test_a_list_joined_to_the_paragraph_above_it_is_split(self):
        self.assert_split("One.\n\nDone when:\n\n- A **replay**\n- B\n", "One.\n\nDone when:* A *replay*\n* B\n\n", "One.\n\nDone when:\n\n* A *replay*\n* B\n\n")

    def test_text_stored_whole_is_left_alone(self):
        source, wiki = "Ends in `code`.\n\n- a *b* c\n\n```\n# no\n- no\n```\n", "Ends in {{code}}.\n\n* a _b_ c\n\n{code}\n# no\n- no\n{code}\n"
        self.assertEqual(split(source, wiki), wiki)
        self.assertEqual(differs(source, wiki), [])


class Spacing(unittest.TestCase):
    def test_a_list_right_under_a_paragraph_gets_a_blank_line(self):
        self.assertEqual(spaced("Instead:\n- a\n  more\n- b\n"), "Instead:\n\n- a\n  more\n- b\n")

    def test_a_code_block_is_left_alone(self):
        self.assertEqual(spaced("```\nrun\n- x\n```\n"), "```\nrun\n- x\n```\n")


if __name__ == "__main__":
    unittest.main()
