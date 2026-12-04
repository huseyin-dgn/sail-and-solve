"""Actual local Chrome UI: auth, two devices, private cloud and verified rank.
Uses the existing installed Playwright setup. No gameplay/storage injection.
Credentials live only in ignored .local files and are never printed.
"""
from pathlib import Path
import json

root = Path(__file__).resolve().parents[1]
credentials = json.loads((root / '.local/ui-user.json').read_text())
original = (root / 'tools/progression_chrome_smoke.py').read_text(encoding='utf-8')
prefix = original[:original.index('    earned_xp, balance =')]
prefix = prefix.replace('127.0.0.1:8765', '127.0.0.1:8767')
prefix = prefix.replace('    errors = []', '''    errors = []
    cloud_writes=[]
    page.on('request',lambda r:cloud_writes.append(r.url) if '/rpc/cloud_put' in r.url else None)''')
extra = r'''
    import re
    import subprocess
    import time
    import urllib.request

    def semantics():
        if page.locator('flt-semantics-placeholder').count():
            page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')
        page.wait_for_timeout(400)

    def wait_body(text, attempts=40):
        for _ in range(attempts):
            if text in body(): return
            page.wait_for_timeout(250)
        raise AssertionError('Expected UI status missing: '+text+'\n'+body())

    def profile():
        rx('Oyuncu profili')

    def login():
        click('Çevrimiçi hesap')
        click('Giriş yap')
        page.get_by_role('textbox').nth(0).fill(credentials['email'])
        page.get_by_label('Şifre',exact=True).fill(credentials['password'])
        click('Giriş yap')
        click('Tamam')
        rx('Geri dön')
        wait_body('Doğrulanmış çevrimiçi oturum')

    def back():
        rx('^Geri')

    def rename(name):
        page.get_by_label('Kullanıcı adı',exact=True).fill(name)
        click('Adı kaydet')

    def accessible_name(locator):
        label=locator.get_attribute('aria-label')
        if label:return label
        snapshot=locator.aria_snapshot()
        match=re.search(r'button "([^"]+)"',snapshot)
        assert match,snapshot
        return match[1]

    # The prefix completed an actual authored Journey and saved 95 XP.
    assert player['xp']==95
    page.reload(wait_until='networkidle');page.wait_for_timeout(1400);semantics()
    profile();login()
    click('Bu yerel profili bağla ve aktar')
    click('Bu yerel profili bağla ve aktar')
    click('Özel bulut yedeği')
    if 'Bulut yedeği kaydedildi' not in body(): click('Şimdi eşitle')
    wait_body('Bulut yedeği kaydedildi')
    device_a=page
    context_b=browser.new_context(viewport={'width':430,'height':932},locale='tr-TR')
    page=context_b.new_page();page.on('pageerror',lambda e:errors.append(str(e)))
    page.goto('http://127.0.0.1:8767',wait_until='networkidle');page.wait_for_timeout(1300);semantics()
    click('Misafir olarak devam et')
    if page.get_by_role('button',name='Atla',exact=True).count():click('Atla')
    profile();login();click('Özel bulut yedeği')
    click('Bulut kopyasını geri yükle');click('Bulut kopyasını geri yükle')
    wait_body('Bulut yedeği kaydedildi')
    _,restored=saved();assert restored['xp']==95 and restored['wallet']['balance']==90
    print('PASS: real two-device cloud restore',flush=True)
    device_b=page

    # Device A changes the same snapshot after B restored revision 1.
    page=device_a;back();back();rename('Captain A')
    click('Çevrimiçi hesap');click('Özel bulut yedeği')
    page.wait_for_timeout(2500)
    if 'Bulut yedeği kaydedildi' not in body():click('Şimdi eşitle')
    wait_body('Bulut yedeği kaydedildi')
    page=device_b;back();back();rename('Captain B')
    click('Çevrimiçi hesap');click('Özel bulut yedeği')
    page.wait_for_timeout(2500);wait_body('İki kopya farklı')
    before,_=saved();assert before['profile']['name']=='Captain B'
    click('Bulut kopyasını geri yükle');click('Bulut kopyasını geri yükle')
    wait_body('Bulut yedeği kaydedildi')
    selected,preserved=saved();assert selected['profile']['name']=='Captain A'
    assert preserved['xp']==95 and preserved['wallet']['balance']==90
    print('PASS: explicit conflict choice',flush=True)

    # A real network outage keeps the local update and resumes on explicit sync.
    back();back();context_b.set_offline(True);rename('Offline Captain')
    click('Çevrimiçi hesap');click('Özel bulut yedeği');page.wait_for_timeout(2600)
    wait_body('Çevrimdışı')
    assert saved()[0]['profile']['name']=='Offline Captain'
    context_b.set_offline(False);back();click('Çevrimiçi durumu yenile')
    wait_body('Doğrulanmış çevrimiçi oturum');click('Özel bulut yedeği')
    click('Şimdi eşitle');wait_body('Bulut yedeği kaydedildi')
    print('PASS: real offline/reconnect',flush=True)

    # Ranked has its own server-issued state and never uploads a private save per move.
    page=device_a;back();back();click('Doğrulanmış Endless beta')
    writes_before=len(cloud_writes)
    click('Sunucudan sıralamalı oturum başlat');page.wait_for_timeout(1500)
    wait_body('Sıralamalı cargo hedefi')
    for turn in range(20):
        if 'Sıralamalı cargo hedefi: 12/12' in body():break
        cargo=page.get_by_role('button',name=re.compile(r' - Yüke dokun:'))
        assert cargo.count()>0,body()
        label=accessible_name(cargo.first)
        color=label.split()[0];units=int(label.split()[1])
        docks=page.get_by_role('button',name=re.compile(r'^[ABC] ·'))
        eligible=[]
        for index in range(docks.count()):
            dock_label=accessible_name(docks.nth(index))
            capacity=re.search(r'(\d+)/(\d+)',dock_label)
            if color in dock_label and capacity and int(capacity[2])-int(capacity[1])>=units:
                eligible.append(index)
        assert eligible,body()
        cargo.first.click();page.wait_for_timeout(650)
        # The existing UI auto-sends when exactly one destination is eligible.
        # An explicit destination click is needed only for multiple candidates.
        if len(eligible)>1:
            docks.nth(eligible[0]).click();page.wait_for_timeout(650)
    assert 'Sıralamalı cargo hedefi: 12/12' in body(),body()
    click('Sunucu doğrulamasına gönder');wait_body('Sunucu doğruladı')
    assert len(cloud_writes)==writes_before,'Per-move cloud upload detected'
    _,ranked_player=saved();assert ranked_player['xp']==95 and ranked_player['wallet']['balance']==90
    # Actual process restart: the verified result must survive in Postgres.
    subprocess.run(['docker','restart','sail-solve-api-gc29'],check=True,capture_output=True)
    for _ in range(40):
        try:
            with urllib.request.urlopen('http://127.0.0.1:8089/health',timeout=1) as response:
                if response.status==200:break
        except Exception:time.sleep(.2)
    page.reload(wait_until='networkidle');page.wait_for_timeout(1500);semantics()
    profile();click('Doğrulanmış Endless beta');click('Doğrulanmış sıralamayı yenile')
    wait_body('Captain-');assert 'Doğrulanmış en iyi skor' in body()
    assert not errors,errors
    print(json.dumps({'result':'PASS','realJourneyXp':95,'twoDeviceRestore':True,
        'conflictChoice':True,'offlineReconnect':True,'rankedRealReplay':True,
        'rankedPrivateRewardDelta':0,'rankedMoveCloudWrites':len(cloud_writes)-writes_before,
        'dockerRestartPreservedScore':True,'jsErrors':errors},ensure_ascii=False))
    browser.close()
'''
exec(compile(prefix + extra, str(root / 'tools/backend_chrome_smoke.py'), 'exec'))
