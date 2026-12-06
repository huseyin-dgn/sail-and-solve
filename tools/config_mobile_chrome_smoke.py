"""GC39 rendered Web app: public refresh, sticky daily period, real remote play.
Only UI actions mutate app state; browser storage is read for evidence only.
"""
import json
import re
import time
from pathlib import Path
from playwright.sync_api import sync_playwright
from config_chrome_smoke import login, action, fixture

OUT = Path('docs/verification/gc39')

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=r'C:\Program Files\Google\Chrome\Application\chrome.exe', headless=True)
    ctx = browser.new_context(viewport={'width':430,'height':932}, locale='tr-TR')
    page = ctx.new_page()
    errors = []
    last_config = [time.monotonic()]
    page.on('pageerror', lambda e: errors.append(type(e).__name__))
    page.on('request', lambda r: last_config.__setitem__(0, time.monotonic()) if r.url.endswith('/v1/config') else None)
    def body(): return page.locator('body').aria_snapshot()
    def click(name, exact=True):
        target = page.get_by_role('button', name=name, exact=exact).first
        # Flutter lazily materializes semantics only for the visible viewport.
        # Scroll the rendered canvas; do not navigate by injecting app state.
        for delta in [600, 600, 600, 600, -3000, 600, 600, 600]:
            if target.count(): break
            page.mouse.move(215, 650)
            page.mouse.wheel(0, delta)
            page.wait_for_timeout(250)
        target.evaluate('(e)=>e.click()', timeout=5000)
        page.wait_for_timeout(450)
    def rx(s): click(re.compile(s), False)
    def back():
        rx(r'^(Back|Geri|Geri dön)$')
    def saved():
        raw = page.evaluate('''() => Object.values(localStorage).map(v=>{
          try{let x=JSON.parse(v);if(typeof x==='string')x=JSON.parse(x);return x;}catch{return null;}
        }).find(x=>x&&x.version===1&&x.profile&&x.journeyProfiles)''')
        assert raw, 'No durable app data'
        return raw, raw['playerProfiles']['guest/'+raw['profile']['id']]
    def boot():
        page.goto('http://127.0.0.1:8767', wait_until='networkidle')
        page.wait_for_timeout(1600)
        placeholder=page.locator('flt-semantics-placeholder')
        if placeholder.count(): placeholder.evaluate('(e)=>e.click()')
        page.wait_for_timeout(600)
    def solve():
        page.wait_for_timeout(1100)
        if page.get_by_role('button',name='Başla',exact=True).count(): click('Başla')
        def settle():
            for _ in range(40):
                if 'Liman tamamlandı!' in body(): return
                pause=page.get_by_role('button',name='Duraklat',exact=True)
                if pause.count() and pause.is_enabled(): return
                page.wait_for_timeout(250)
            raise AssertionError('Rendered transfer did not settle')
        settle()
        def moves():
            text=body()
            found=re.search(r'Hamle (\d+)',text)
            cargo=re.search(r'Yük (\d+/\d+)',text)
            ships=tuple(re.findall(r'[ABC] ·[^\n]*? · (\d+/\d+)',text))
            return (int(found[1]) if found else None, cargo[1] if cargo else None, ships, text.count('Yüke dokun:'))
        for _ in range(24):
            if 'Liman tamamlandı!' in body(): break
            before=moves();moved=False
            for color in ['Mercan','Mavi','Altın']:
                cargo=page.get_by_role('button',name=re.compile('^'+color+r' .* - Yüke dokun:'),disabled=False)
                for index in range(cargo.count()):
                    cargo.nth(index).evaluate('(e)=>e.click()');page.wait_for_timeout(350);settle()
                    if 'Liman tamamlandı!' in body() or moves()!=before: moved=True;break
                    for dock in page.get_by_role('button',name=re.compile(r'^[ABC] ·')).all():
                        dock.evaluate('(e)=>e.click()');page.wait_for_timeout(350)
                        if page.get_by_role('alertdialog').count():
                            click('İptal')
                        settle()
                        if 'Liman tamamlandı!' in body() or moves()!=before: moved=True;break
                    if moved:break
                if moved:break
            assert moved,'No real legal shipment'
        assert 'Liman tamamlandı!' in body()
        page.wait_for_timeout(500)
    try:
        admin=login(browser,'publisher')
        active=json.loads(admin.locator('#active').inner_text())
        if active['config']['maintenance'] and active['config']['announcementEn']=='GC39 local verified announcement':
            admin.locator('#target').fill(str(fixture['original']['revision']));action(admin,'#rollback')
        start=time.monotonic();boot()
        click('Misafir olarak devam et')
        if page.get_by_role('button',name='Atla',exact=True).count(): click('Atla')
        rx('^Oyuncu profili');click('Günlük görevler')
        before,_=saved()
        daily_before=before['dailyProfiles']
        active=json.loads(admin.locator('#active').inner_text())
        config=dict(active['config'],maintenance=True,dailyCount=1,minimumBuild=999,
                    announcementTr='GC39 yerel duyuru',announcementEn='GC39 local verified announcement')
        admin.locator('#draft').fill(json.dumps(config));action(admin,'#stage');action(admin,'#publish')
        back();back();click('Ayarlar');click('Hizmet durumu')
        page.wait_for_timeout(max(0,int((16-(time.monotonic()-last_config[0]))*1000)))
        with page.expect_response(lambda r: r.url.endswith('/v1/config') and r.status == 200):
            click('Yapılandırmayı yenile')
        page.wait_for_timeout(600)
        assert 'GC39 yerel duyuru' in body() and 'bakım nedeniyle' in body()
        assert 'Daha yeni uygulama sürümü öneriliyor.' in body()
        after,_=saved();assert after['dailyProfiles']==daily_before
        print('PASS: refresh, announcement, maintenance/advisory and sticky daily period', flush=True)
        back();back();rx('^Oyuncu profili');click('Beta içerik')
        click('Uzaktan içerik paketleri')
        click('Aç / indir')
        page.wait_for_timeout(1500)
        assert 'Açık paket '+fixture['packId'][:8] in body()
        click('Beta bölüm 1',False)
        OUT.joinpath('chrome-game-start-aria.txt').write_text(body(),encoding='utf-8')
        solve()
        won,player=saved();xp,balance=player['xp'],player['wallet']['balance']
        assert xp>0 and fixture['packId'] in json.dumps(won['journeyProfiles'])
        print('PASS: genuine remote level win and durable reward/progress', flush=True)
        rx('Bölüm seçimi')
        boot()
        rx('^Oyuncu profili');click('Beta içerik');click('Uzaktan içerik paketleri')
        page.wait_for_timeout(1000)
        assert 'Açık paket '+fixture['packId'][:8] in body()
        ctx.set_offline(True)
        click('Beta bölüm 1',False);solve()
        _,again=saved();assert (again['xp'],again['wallet']['balance'])==(xp,balance)
        ctx.set_offline(False)
        rx('Bölüm seçimi');back();back();back()
        assert 'GC39 yerel duyuru' in body()
        click('Oyna');rx('Journey');click('Bölümleri gör');rx('1. İlk yükleme');solve()
        bundled,_=saved();assert len(bundled['journeyProfiles'])>=1
        # Return to original policy; preserve published history and all player data.
        action(admin,'#refresh');admin.locator('#target').fill(str(active['revision']));action(admin,'#rollback')
        action(admin,'#stage')
        assert not errors
        OUT.joinpath('chrome-mobile.json').write_text(json.dumps({
            'result':'PASS','configRefreshAnnouncement':True,'maintenanceAdvisory':True,
            'sameUtcPeriodMissionsPreserved':True,'nextPeriod':'controller unit proof',
            'realRemoteCoreWin':True,'savedJourneyReload':True,'cachedOfflineReplay':True,
            'duplicateRewardPrevented':True,'bundledJourneyWin':True,'javascriptErrors':errors,
            'actions':'rendered accessibility DOM; no storage writes or injected game state'},indent=2))
    except Exception:
        OUT.joinpath('chrome-mobile-last-aria.txt').write_text(body(),encoding='utf-8')
        raise
    finally:
        browser.close()
print('PASS: real mobile Chrome refresh, daily stickiness, remote Journey win/reload/offline/no duplicate reward and bundled win.')
