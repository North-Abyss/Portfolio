#!/usr/bin/env python3
"""
[WHAT]
Zero-dependency static-site integrity gate for Yuvanesh KS Portfolio.

[WHY]
Verifies canonical data parity (_data/data.js == Assets/resume-data.json),
JSON-LD structured data validity across HTML pages, and well-formed XML in
sitemap.xml in <1s without Node, npm, or external dependencies.
"""

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HTML_PAGES = [
    "index.html",
    "Projects.html",
    "Commercial.html",
    "Updates.html",
    "Contact.html",
]


def check_data_parity() -> list[str]:
    errors: list[str] = []
    data_js = (ROOT / "_data" / "data.js").read_text(encoding="utf-8")
    m = re.search(r"window\.PORTFOLIO_DATA\s*=\s*(\{.*\})\s*;?\s*$", data_js, re.S)
    if not m:
        return ["_data/data.js: missing window.PORTFOLIO_DATA JSON payload"]

    try:
        js_obj = json.loads(m.group(1))
    except json.JSONDecodeError as exc:
        return [f"_data/data.js: invalid JSON payload ({exc})"]

    try:
        resume_obj = json.loads(
            (ROOT / "Assets" / "resume-data.json").read_text(encoding="utf-8")
        )
    except Exception as exc:
        return [f"Assets/resume-data.json: failed to parse JSON ({exc})"]

    if js_obj != resume_obj:
        errors.append(
            "Parity mismatch: _data/data.js and Assets/resume-data.json differ"
        )
    return errors


def check_json_ld() -> list[str]:
    errors: list[str] = []
    pattern = re.compile(
        r'<script\s+type=["\']application/ld\+json["\']>(.*?)</script>', re.S
    )
    for page in HTML_PAGES:
        path = ROOT / page
        if not path.exists():
            errors.append(f"Missing HTML page: {page}")
            continue
        blocks = pattern.findall(path.read_text(encoding="utf-8"))
        if not blocks:
            errors.append(f"{page}: missing application/ld+json block")
            continue
        for idx, block in enumerate(blocks, 1):
            try:
                json.loads(block)
            except json.JSONDecodeError as exc:
                errors.append(f"{page}: invalid JSON-LD block #{idx} ({exc})")
    return errors


def check_sitemap() -> list[str]:
    try:
        ET.parse(ROOT / "sitemap.xml")
        return []
    except Exception as exc:
        return [f"sitemap.xml: invalid XML ({exc})"]


def main() -> int:
    errors = check_data_parity() + check_json_ld() + check_sitemap()
    if errors:
        print("Portfolio verification failed:")
        for err in errors:
            print(f"  - {err}")
        return 1
    print("Portfolio static gate passed: data parity, JSON-LD, and sitemap.xml OK.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
