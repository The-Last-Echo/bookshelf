import unittest

from extract_release_notes import extract_release_notes


class ExtractReleaseNotesTest(unittest.TestCase):
    def test_extracts_the_requested_version_until_the_next_section(self):
        changelog = """# Journal

## [Non publié]

## [1.2.3] - 2026-12-12

### Ajouté

- La fonctionnalité publiée.

## [1.2.2] - 2026-12-01

- Une ancienne modification.
"""
        self.assertEqual(
            extract_release_notes("1.2.3", changelog),
            "## [1.2.3] - 2026-12-12\n\n### Ajouté\n\n- La fonctionnalité publiée.\n",
        )

    def test_fails_when_version_is_invalid(self):
        with self.assertRaisesRegex(ValueError, "Invalid release version"):
            extract_release_notes("v1.2.3", "## [1.2.3]\n")

    def test_fails_when_version_section_is_missing(self):
        with self.assertRaisesRegex(ValueError, "has no section"):
            extract_release_notes("1.2.3", "## [1.2.2]\n")

    def test_fails_when_version_section_is_ambiguous(self):
        with self.assertRaisesRegex(ValueError, "multiple sections"):
            extract_release_notes("1.2.3", "## [1.2.3]\n\n## [1.2.3] - 2026-12-12\n")


if __name__ == "__main__":
    unittest.main()
