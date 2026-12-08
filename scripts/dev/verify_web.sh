#!/usr/bin/env bash

# ==============================================================================
# Static Web Verification Helper (Portfolio)
# Tests local/live HTTP responses, verifies HTML/Playwright console errors,
# and writes slim logs + screenshots strictly inside workspace/audit/.
# ==============================================================================

set -e

URL="${1:-http://localhost:8080}"
OUTPUT_DIR="workspace/audit"
CONSOLE_LOG="$OUTPUT_DIR/web_console.log"
mkdir -p "$OUTPUT_DIR"

echo "Verifying web application at $URL..."

HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$URL" || echo "000")

if [[ "$HTTP_STATUS" =~ ^(200|301|302|304)$ ]]; then
    echo "HTTP Connection Successful (Status: $HTTP_STATUS)"
else
    echo "Web server not reachable or returned error status: $HTTP_STATUS"
    exit 1
fi

if python3 -c "import playwright" 2>/dev/null; then
    echo "Running Playwright browser validation..."
    python3 - <<EOF
import sys
from playwright.sync_api import sync_playwright

url = "$URL"
screenshot_path = "$OUTPUT_DIR/browser_screenshot.png"
log_path = "$CONSOLE_LOG"

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True)
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    errors = []
    page.on("pageerror", lambda err: errors.append(f"[pageerror] {err}"))
    page.on("console", lambda msg: errors.append(f"[{msg.type}] {msg.text}") if msg.type == "error" else None)

    page.goto(url, wait_until="networkidle")
    page.screenshot(path=screenshot_path)
    print(f"Page Title: {page.title()}")
    browser.close()

unique_errors = list(dict.fromkeys(errors))
with open(log_path, "w", encoding="utf-8") as fh:
    fh.write("\n".join(unique_errors) + ("\n" if unique_errors else ""))

if unique_errors:
    print(f"{len(unique_errors)} console/page error(s) detected (saved to {log_path}):")
    for line in unique_errors[:5]:
        print(f"   - {line[:220]}")
    if len(unique_errors) > 5:
        print(f"   ... ({len(unique_errors) - 5} more in {log_path})")
    sys.exit(1)

print(f"Screenshot captured: {screenshot_path}")
print("Zero browser console errors!")
EOF
else
    curl -s "$URL" > "$OUTPUT_DIR/page_dump.html"
    if grep -q -i "<html" "$OUTPUT_DIR/page_dump.html"; then
        echo "Valid HTML document structure verified ($OUTPUT_DIR/page_dump.html)."
    else
        echo "Response received but does not contain valid HTML."
        exit 1
    fi
fi
