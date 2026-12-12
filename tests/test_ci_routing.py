import pathlib
import unittest


class TestCIRouting(unittest.TestCase):
    def test_public_generic_ci_uses_ephemeral_hosted_runners(self):
        root = pathlib.Path(__file__).resolve().parents[1]
        for rel in ('.github/workflows/factory-gate.yml', '.github/workflows/kitchen-ci.yml'):
            text = (root / rel).read_text(encoding='utf-8')
            self.assertIn('runs-on: ubuntu-latest', text, rel)
            self.assertNotIn('dark-factory]', text, rel)
            self.assertNotIn('actions/checkout@v', text, rel)
            self.assertRegex(text, r'actions/checkout@[0-9a-f]{40}', rel)

    def test_pr_validation_token_is_read_only(self):
        root = pathlib.Path(__file__).resolve().parents[1]
        for rel in ('.github/workflows/factory-gate.yml', '.github/workflows/kitchen-ci.yml'):
            text = (root / rel).read_text(encoding='utf-8')
            self.assertRegex(text, r'permissions:\n  contents: read', rel)


if __name__ == '__main__':
    unittest.main()
