"""Actual local release app: genuine Journey reward, paid hint, final score/reload.
Uses the existing installed Chrome/Playwright setup; creates no screenshots.
"""
import json
import re
from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    browser = p.chromium.launch(
        executable_path=r'C:\Program Files\Google\Chrome\Application\chrome.exe', headless=True)
    page = browser.new_page(viewport={'width': 430, 'height': 932}, locale='tr-TR')
    errors = []
    page.on('pageerror', lambda e: errors.append(str(e)))
    page.goto('http://127.0.0.1:8765', wait_until='networkidle')
    page.wait_for_timeout(1500)
    page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')

    def body():
        return page.locator('body').aria_snapshot()

    def click(name, exact=True):
        try:
            page.get_by_role('button', name=name, exact=exact).first.click(timeout=15000)
        except Exception:
            print(body(), flush=True)
            raise
        page.wait_for_timeout(450)

    def rx(name):
        click(re.compile(name), False)

    def saved():
        raw = page.evaluate('''() => Object.values(localStorage).map(v => {
          try { let x=JSON.parse(v); if(typeof x==='string') x=JSON.parse(x); return x; }
          catch { return null; }
        }).find(x => x && x.version===1 && x.profile && x.journeyProfiles)''')
        assert raw, 'No actual saved profile found'
        return raw, raw['playerProfiles']['guest/' + raw['profile']['id']]

    click('Misafir olarak devam et')
    if page.get_by_role('button', name='Atla', exact=True).count(): click('Atla')
    click('Oyna')
    click('Journey Yeni', False)
    click('Bölümleri gör')
    click('1. İlk yükleme', False)
    page.wait_for_timeout(1400)
    assert 'Hamle 24' in body()

    def moves():
        found = re.search(r'Hamle (\d+)', body())
        return int(found.group(1)) if found else None

    # Only visible, engine-accessible cargo and actual on-scene berths are used.
    # This bounded greedy walkthrough is specific to the first authored level.
    for turn in range(24):
        if 'Liman tamamlandı!' in body(): break
        before = moves()
        moved = False
        for color in ['Mercan', 'Mavi', 'Altın']:
            candidates = page.get_by_role('button', name=re.compile(r'^' + color + r' .* - Yüke dokun:'))
            for index in range(candidates.count()):
                candidates.nth(index).click(timeout=5000)
                page.wait_for_timeout(350)
                if 'Liman tamamlandı!' in body() or moves() != before:
                    moved = True
                    break
                docks = page.get_by_role('button', name=re.compile(r'^[ABC] ·'))
                for dock in docks.all():
                    dock.click(timeout=5000)
                    page.wait_for_timeout(350)
                    if 'Liman tamamlandı!' in body() or moves() != before:
                        moved = True
                        break
                if moved: break
            if moved: break
        assert moved, 'No genuine shipment found: ' + body()
    assert 'Liman tamamlandı!' in body(), body()
    page.wait_for_timeout(500)
    assert re.search(r'\+[1-9]\d* XP', body()), body()
    data, player = saved()
    earned_xp, balance = player['xp'], player['wallet']['balance']
    assert earned_xp > 0 and balance >= 5
    rx('Bölüm seçimi')
    rx('Geri dön')
    rx('Mod seçimine dön')
    rx('Endless Ufkun')
    rx('Oyunu başlat')
    click('Yeni oyun')
    page.wait_for_timeout(1300)
    rx('Yardım|İpucu')
    page.get_by_role('menuitem', name='Geliştirme ipucu: 5 oyun parası', exact=True).click()
    page.wait_for_timeout(450)
    click('Onayla')
    page.wait_for_timeout(600)
    data, paid = saved()
    assert paid['wallet']['balance'] == balance - 5
    owner = 'guest/' + data['profile']['id']
    assistance = data['endlessProfiles'][owner]['canonical']['assistance']
    assert assistance['paidHints'] == 1 and assistance['used']['hint'] == 1
    click('Duraklat')
    click('Oturumu sonlandır')
    click('Sonlandır')
    page.wait_for_timeout(600)
    assert 'Skor:' in body(), body()
    data, ended = saved()
    assert ended['xp'] == earned_xp and len(ended['recent']) == 1
    page.reload(wait_until='networkidle')
    page.wait_for_timeout(1500)
    _, loaded = saved()
    assert loaded['xp'] == ended['xp'] and loaded['wallet']['balance'] == balance - 5
    assert len(loaded['recent']) == 1 and loaded['processed'] == ended['processed']
    assert not errors, errors
    print(json.dumps({'result': 'PASS', 'journeyXp': earned_xp, 'walletAfterHint': balance - 5,
                      'paidHints': 1, 'freeHintsSpent': 0, 'endlessResults': 1, 'jsErrors': errors}))
    browser.close()
