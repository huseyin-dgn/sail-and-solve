"""Real release app store: earned offline credit + explicit local DB fixture.
No game/score/storage injection, payments, ad requests or screenshots.
"""
from pathlib import Path
import json

root = Path(__file__).resolve().parents[1]
credentials = json.loads((root / '.local/ui-user.json').read_text(encoding='utf-8'))
original = (root / 'tools/progression_chrome_smoke.py').read_text(encoding='utf-8')
prefix = original[:original.index('    earned_xp, balance =')]
prefix = prefix.replace('127.0.0.1:8765', '127.0.0.1:8767')
extra = r'''
    import subprocess
    import time
    import urllib.request

    def wait_body(value):
        for _ in range(100):
            if value in body():return
            page.wait_for_timeout(250)
        raise AssertionError('Expected actual server UI: '+value+'\n'+body())

    earned_xp, balance = player['xp'], player['wallet']['balance']
    assert earned_xp == 95 and balance == 90
    rx('Bölüm seçimi');rx('Geri dön');rx('Mod seçimine dön')
    rx('Endless Ufkun');rx('Oyunu başlat');click('Yeni oyun')
    page.wait_for_timeout(1000);click('Duraklat');click('Mağaza · geliştirme')
    rx('Geliştirme ipucu: 5 oyun parası');click('Tamam')
    page.wait_for_timeout(600)
    assert 'İpucu:' in body(), body()
    data, paid = saved()
    owner = 'guest/' + data['profile']['id']
    assistance = data['endlessProfiles'][owner]['canonical']['assistance']
    assert assistance['paidHints'] == 1 and assistance['used']['hint'] == 1
    assert paid['wallet']['balance'] == 85 and paid['xp'] == 95
    print('PASS: real earned personal credits -> catalog hint -> real engine effect',flush=True)

    # Authenticate from the existing profile entry, preserving the personal run.
    rx('^Geri');click('Kaydet ve çık');page.wait_for_timeout(600)
    rx('Geri dön');rx('Mod seçimine dön');rx('^Geri')
    rx('Oyuncu profili');click('Çevrimiçi hesap');click('Giriş yap')
    email=page.get_by_role('textbox').nth(0)
    email.click();page.wait_for_timeout(200);email.fill(credentials['email'])
    password=page.get_by_label('Şifre',exact=True)
    password.click();page.wait_for_timeout(200)
    password.press_sequentially(credentials['password'],delay=30)
    page.keyboard.press('Tab');page.wait_for_timeout(350)
    click('Giriş yap');click('Tamam');rx('Geri dön');page.wait_for_timeout(900)
    click('Bu yerel profili bağla ve aktar');click('Bu yerel profili bağla ve aktar')
    click('Özel bulut yedeği');page.wait_for_timeout(1100)
    if 'Bulut yedeği kaydedildi' not in body():click('Şimdi eşitle')
    for _ in range(40):
        if 'Bulut yedeği kaydedildi' in body():break
        page.wait_for_timeout(250)
    assert 'Bulut yedeği kaydedildi' in body(),body()
    rx('^Geri')
    rx('^Geri');click('Mağaza · geliştirme');page.wait_for_timeout(1200)
    wait_body('Sunucu geliştirme kredisi: 25')
    click('Sunucu ipucu hakkı al · 5 kredi');click('Tamam')
    page.wait_for_timeout(1200)
    wait_body('Sunucu geliştirme kredisi: 20')
    assert 'Kullanılabilir' in body(),body()
    assert saved()[1]['wallet']['balance']==85
    assert 'platform mağazası kullanılamıyor' in body()
    print('PASS: explicit server-only fixture 25 -> real API/DB purchase 20; personal wallet unchanged',flush=True)

    # Reopen the actual saved run and consume its account-bound entitlement.
    rx('^Geri');rx('^Geri');click('Oyna');rx('Endless Ufkun');rx('Oyunu başlat')
    click('Devam et');page.wait_for_timeout(900)
    if page.get_by_role('button',name='Duraklat',exact=True).count():click('Duraklat')
    click('Mağaza · geliştirme');page.wait_for_timeout(900)
    click('Hakkı bu kişisel oturumda kullan');click('Tamam')
    page.wait_for_timeout(900)
    wait_body('Kullanıldı')
    assert 'İpucu:' in body(),body()
    data, applied = saved()
    assistance=data['endlessProfiles'][owner]['canonical']['assistance']
    assert assistance['paidHints']==2 and assistance['used']['hint']==2
    assert applied['wallet']['balance']==85 and applied['xp']==95
    print('PASS: server entitlement -> actual prepared Core hint, no personal debit or rewards',flush=True)

    subprocess.run(['docker','restart','sail-solve-api-gc29'],check=True,capture_output=True)
    for _ in range(40):
        try:
            with urllib.request.urlopen('http://127.0.0.1:8089/health',timeout=1) as response:
                if response.status==200:break
        except Exception:time.sleep(.2)
    page.reload(wait_until='networkidle');page.wait_for_timeout(1300)
    if page.locator('flt-semantics-placeholder').count():
        page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')
    rx('Oyuncu profili');click('Mağaza · geliştirme');page.wait_for_timeout(1000)
    wait_body('Sunucu geliştirme kredisi: 20')
    assert 'Kullanıldı' in body(),body()
    assert saved()[1]['wallet']['balance']==85
    assert not errors,errors
    print(json.dumps({'result':'PASS','earnedPersonalCredits':90,'personalAfterHint':85,
        'serverFixtureCredit':25,'serverAfterPurchase':20,'actualEnginePaidHints':2,
        'freeHintsSpent':0,'serverEntitlementConsumedOnce':True,
        'restartPreservedLedger':True,'liveAds':False,'realPayments':False,'jsErrors':errors}))
    browser.close()
'''
exec(compile(prefix + extra, str(root / 'tools/store_chrome_smoke.py'), 'exec'))
