import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tool"))

import check_i18n_parity as parity  # noqa: E402


class TestCheckI18nParity(unittest.TestCase):
    def _write_lang(self, root: Path, lang: str, data: dict) -> None:
        (root / f"{lang}.json").write_text(
            json.dumps(data, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

    def test_passes_when_all_languages_match_source_keys_and_placeholders(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            langs = ["de", "en", "es", "fr"]
            self._write_lang(root, "languages", {"languages": [{"code": l} for l in langs]})
            self._write_lang(root, "de", {"a": "Hallo {name}", "b": "Start"})
            self._write_lang(root, "en", {"a": "Hello {name}", "b": "Start"})
            self._write_lang(root, "es", {"a": "Hola {name}", "b": "Iniciar"})
            self._write_lang(root, "fr", {"a": "Bonjour {name}", "b": "Démarrer"})

            ok, errors = parity.verify_i18n_parity(root, source_lang="de", target_langs=langs)
            self.assertTrue(ok, f"Expected parity pass, got: {errors}")
            self.assertEqual(errors, [])

    def test_detects_missing_extra_empty_and_placeholder_mismatches(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            langs = ["de", "en"]
            self._write_lang(root, "de", {"hello": "Hallo {user}", "play": "Spielen"})
            self._write_lang(
                root,
                "en",
                {
                    "hello": "Hello {wrong}",
                    "extra_key": "Stale",
                },
            )

            ok, errors = parity.verify_i18n_parity(root, source_lang="de", target_langs=langs)
            self.assertFalse(ok)
            joined = "\n".join(errors)
            self.assertIn("play", joined)
            self.assertIn("extra_key", joined)
            self.assertIn("hello", joined)

    def test_detects_empty_translation_string(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            langs = ["de", "en"]
            self._write_lang(root, "de", {"ok": "Bereit"})
            self._write_lang(root, "en", {"ok": "   "})

            ok, errors = parity.verify_i18n_parity(root, source_lang="de", target_langs=langs)
            self.assertFalse(ok)
            self.assertTrue(any("empty" in e.lower() for e in errors))

    def test_real_repo_i18n_directory_passes_parity(self) -> None:
        repo_i18n = Path(__file__).resolve().parents[2] / "i18n"
        ok, errors = parity.verify_i18n_parity(repo_i18n)
        self.assertTrue(ok, f"Repo i18n parity failed: {errors}")


if __name__ == "__main__":
    unittest.main()
