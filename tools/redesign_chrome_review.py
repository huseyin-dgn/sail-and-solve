"""Local release-app smoke and screenshots; uses installed Chrome, no upload."""
from pathlib import Path
import re
from playwright.sync_api import sync_playwright

OUT = Path(__file__).resolve().parents[1] / 'docs/screenshots/redesign'
OUT.mkdir(parents=True, exist_ok=True)

with sync_playwright() as p:
    browser = p.chromium.launch(
        executable_path=r'C:\Program Files\Google\Chrome\Application\chrome.exe',
        headless=True, args=['--no-sandbox'])
    page = browser.new_page(viewport={'width': 393, 'height': 852})
    errors = []
    page.on('pageerror', lambda e: errors.append(str(e)))
    page.goto('http://127.0.0.1:8765', wait_until='networkidle')
    page.wait_for_timeout(2000)
    page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')

    def snap(name):
        page.screenshot(path=str(OUT / f'{name}.png'))

    def click(name, exact=True):
        page.get_by_role('button', name=name, exact=exact).first.click(timeout=15000)
        page.wait_for_timeout(750)

    def rx(pattern):
        click(re.compile(pattern), False)

    snap('after-entry')
    click('Giriş yap')
    snap('auth-centered')
    rx('Geri dön')
    click('Misafir olarak devam et')
    if page.get_by_role('button', name='Atla', exact=True).count():
        click('Atla')
    click('Oyna')
    click('Journey Yeni', False)
    click('Bölümleri gör')
    snap('journey-map')
    click('1. İlk yükleme', False)
    page.wait_for_timeout(1500)
    status = page.locator('body').aria_snapshot()
    assert 'Hamle 24' in status and '0/12' in status, status
    snap('journey-normal-portrait')
    for width, height in [(320, 568), (393, 852), (430, 932),
                          (768, 1024), (1440, 900), (1600, 900)]:
        page.set_viewport_size({'width': width, 'height': height})
        page.wait_for_timeout(500)
        snap(f'chrome-responsive-{width}x{height}')
        assert 'Hamle 24' in page.locator('body').aria_snapshot()
    page.set_viewport_size({'width': 393, 'height': 852})
    page.wait_for_timeout(500)
    click('Mercan 2 - Yüke dokun:', False)
    snap('selected-cargo-targets')
    click('A · Mercan', False)
    page.wait_for_timeout(600)
    status = page.locator('body').aria_snapshot()
    assert 'Hamle 23' in status, status
    snap('first-transfer')
    click('Duraklat')
    snap('pause')
    rx('Yeniden başlat')
    page.wait_for_timeout(1200)
    assert 'Hamle 24' in page.locator('body').aria_snapshot()
    page.set_viewport_size({'width': 1440, 'height': 900})
    page.wait_for_timeout(1000)
    snap('journey-landscape')
    click('Duraklat')
    rx('Bölüm seçimi')
    if page.get_by_role('alertdialog').count():
        rx('Bölüm seçimi')
    rx('Geri dön')
    rx('Mod seçimine dön')
    rx('Endless Ufkun')
    rx('Oyunu başlat')
    click('Yeni oyun')
    page.wait_for_timeout(1200)
    snap('endless-landscape')
    click('Mercan 1 - Yüke dokun:', False)
    page.wait_for_timeout(600)
    click('Duraklat')
    paused = page.locator('body').aria_snapshot()
    assert not re.search('Bölüm seçimi|Yeniden başlat', paused), paused
    rx('Kaydet ve')
    click('Devam et')
    snap('endless-resume')
    click('Devam et')
    click('Duraklat')
    rx('Kaydet ve')
    page.reload(wait_until='networkidle')
    page.wait_for_timeout(2000)
    if page.locator('flt-semantics-placeholder').count():
        page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')
    click('Oyna')
    rx('Endless Ufkun')
    rx('Oyunu başlat')
    click('Devam et')
    click('Devam et')
    click('Duraklat')
    rx('Oturumu sonlandır')
    click('Sonlandır')
    snap('endless-final-result')
    assert 'Endless tamamlandı' in page.locator('body').aria_snapshot()
    assert not errors, errors
    print('PASS: Chrome release startup, first transfer, restart, Journey, '
          'Endless save/continue/reload; no JS page errors.')
    browser.close()
