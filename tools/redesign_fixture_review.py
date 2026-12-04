"""Capture actual Flutter/Chrome development scenes from the separate review build."""
from pathlib import Path
from playwright.sync_api import sync_playwright

out = Path(__file__).resolve().parents[1] / 'docs/screenshots/redesign'
scenes = [('normal', 393, 852), ('30-cargo', 1440, 900),
          ('48-narrow', 393, 852), ('96-technical', 1440, 900),
          ('future-pending', 393, 852), ('linked', 1440, 900),
          ('consequence', 393, 852), ('balance', 393, 852),
          ('transformation', 393, 852), ('won', 393, 852), ('lost', 393, 852),
          ('generated30-verified', 1440, 900), ('generated48-verified', 1440, 900)]
with sync_playwright() as p:
    browser = p.chromium.launch(
        executable_path=r'C:\Program Files\Google\Chrome\Application\chrome.exe',
        headless=True)
    for scene, width, height in scenes:
        page = browser.new_page(viewport={'width': width, 'height': height})
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))
        page.goto(f'http://127.0.0.1:8766/?scene={scene}', wait_until='networkidle')
        page.wait_for_selector('flt-semantics-placeholder', timeout=30000)
        page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')
        page.wait_for_timeout(1000)
        snapshot = page.locator('body').aria_snapshot()
        assert 'Moves' in snapshot, (scene, snapshot)
        if scene == 'won': assert 'Harbor complete' in snapshot or 'completed' in snapshot.lower(), snapshot
        if scene == 'lost': assert 'Restart' in snapshot, snapshot
        assert not errors, errors
        page.screenshot(path=str(out / f'review-{scene}.png'))
        print('CAPTURED', scene)
        page.close()
    browser.close()
print('PASS: actual Chrome development scene captures; no mock inventory or concept images.')
