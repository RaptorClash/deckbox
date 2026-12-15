#!/usr/bin/env python3
"""Verifies 13-language i18n parity: matching key sets, non-empty values, and placeholders."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

DEFAULT_LANGUAGES = [
    "de", "en", "fr", "es", "it", "ja", "ko",
    "zh-Hans", "zh-Hant", "pt", "nl", "pl", "ru",
]
PLACEHOLDER_RE = re.compile(r"\{([a-zA-Z0-9_]+)\}")


def _load_target_langs(i18n_dir: Path, target_langs: list[str] | None) -> list[str]:
    if target_langs is not None:
        return list(target_langs)
    langs_file = i18n_dir / "languages.json"
    if langs_file.is_file():
        data = json.loads(langs_file.read_text(encoding="utf-8"))
        if isinstance(data, list):
            codes = [str(item["code"]) for item in data if isinstance(item, dict) and "code" in item]
            if codes:
                return codes
        elif isinstance(data, dict) and isinstance(data.get("languages"), list):
            codes = [str(item["code"]) for item in data["languages"] if isinstance(item, dict) and "code" in item]
            if codes:
                return codes
    return list(DEFAULT_LANGUAGES)


def _placeholders(value: str) -> set[str]:
    return set(PLACEHOLDER_RE.findall(value))


def verify_i18n_parity(
    i18n_dir: Path,
    source_lang: str = "de",
    target_langs: list[str] | None = None,
) -> tuple[bool, list[str]]:
    errors: list[str] = []
    source_path = i18n_dir / f"{source_lang}.json"
    if not source_path.is_file():
        return False, [f"Missing source i18n file: {source_path}"]

    source_data = json.loads(source_path.read_text(encoding="utf-8"))
    if not isinstance(source_data, dict):
        return False, [f"Source i18n file must be a JSON object: {source_path}"]

    langs = _load_target_langs(i18n_dir, target_langs)
    if source_lang not in langs:
        langs.insert(0, source_lang)

    source_keys = set(source_data.keys())

    for lang in langs:
        lang_path = i18n_dir / f"{lang}.json"
        if not lang_path.is_file():
            errors.append(f"[{lang}] Missing translation file: {lang_path}")
            continue
        try:
            lang_data = json.loads(lang_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            errors.append(f"[{lang}] Invalid JSON: {exc}")
            continue

        if not isinstance(lang_data, dict):
            errors.append(f"[{lang}] Translation root must be a JSON object")
            continue

        lang_keys = set(lang_data.keys())
        missing = sorted(source_keys - lang_keys)
        extra = sorted(lang_keys - source_keys)
        if missing:
            errors.append(f"[{lang}] Missing keys ({len(missing)}): {', '.join(missing[:10])}")
        if extra:
            errors.append(f"[{lang}] Extra keys ({len(extra)}): {', '.join(extra[:10])}")

        for key in sorted(source_keys & lang_keys):
            val = lang_data[key]
            if not isinstance(val, str) or not val.strip():
                errors.append(f"[{lang}] Empty or non-string value for key '{key}'")
                continue
            src_val = source_data[key]
            if isinstance(src_val, str):
                src_ph = _placeholders(src_val)
                tgt_ph = _placeholders(val)
                if src_ph != tgt_ph:
                    errors.append(
                        f"[{lang}] Placeholder mismatch on '{key}': expected {sorted(src_ph)}, got {sorted(tgt_ph)}"
                    )

    return len(errors) == 0, errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify i18n JSON parity across all supported languages.")
    parser.add_argument(
        "--dir",
        type=Path,
        default=Path(__file__).resolve().parents[1] / "i18n",
        help="Path to the i18n directory",
    )
    parser.add_argument("--source", default="de", help="Source language code (default: de)")
    args = parser.parse_args()

    ok, errors = verify_i18n_parity(args.dir, source_lang=args.source)
    if not ok:
        for err in errors:
            print(err, file=sys.stderr)
        return 1
    langs = _load_target_langs(args.dir, None)
    print(f"i18n parity OK ({len(langs)} languages verified against {args.source}.json)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
