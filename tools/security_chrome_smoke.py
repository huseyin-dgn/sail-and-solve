"""Actual release UI: login, explicit cloud binding, closure, local data preserved.
Reuses installed Chrome/Playwright. No gameplay/storage injection or screenshots.
"""
import json
from pathlib import Path

root=Path(__file__).resolve().parents[1]
credentials=json.loads((root/'.local/gc34-ui-user.json').read_text(encoding='utf-8'))
original=(root/'tools/progression_chrome_smoke.py').read_text(encoding='utf-8')
prefix=original[:original.index("    click('Oyna')")].replace('127.0.0.1:8765','127.0.0.1:8767')
extra=r'''
    import subprocess

    # Do not print ARIA/form contents, even when an auth action fails.
    def click(name,exact=True):
        page.get_by_role('button',name=name,exact=exact).first.click(timeout=15000)
        page.wait_for_timeout(400)
    def wait_body(value):
        for _ in range(100):
            if value in body():return
            page.wait_for_timeout(250)
        raise AssertionError('Expected security UI state missing')
    def personal():
        raw=page.evaluate("""() => Object.values(localStorage).map(v=>{
          try {let x=JSON.parse(v);if(typeof x==='string')x=JSON.parse(x);return x;} catch{return null;}
        }).find(x=>x && x.version===1 && x.profile)""")
        assert raw
        return {key:raw.get(key) for key in ['profile','journeyProfiles','playerProfiles','endlessProfiles']}

    rx('Oyuncu profili');click('Çevrimiçi hesap');click('Giriş yap')
    page.get_by_role('textbox').nth(0).fill(credentials['email'])
    password=page.get_by_label('Şifre',exact=True)
    password.click();password.press_sequentially(credentials['password'],delay=20)
    page.keyboard.press('Tab');page.wait_for_timeout(350)
    click('Giriş yap');click('Tamam');rx('Geri dön')
    wait_body('Doğrulanmış çevrimiçi oturum')
    click('Bu yerel profili bağla ve aktar');click('Bu yerel profili bağla ve aktar')
    click('Özel bulut yedeği')
    if 'Bulut yedeği kaydedildi' not in body():click('Şimdi eşitle')
    wait_body('Bulut yedeği kaydedildi');before=personal()
    rx('^Geri');click('Çevrimiçi hesabı sil')
    with page.expect_response(lambda r:r.url.endswith('/v1/account/close') and r.request.method=='POST',timeout=20000) as pending:
        click('Çevrimiçi hesabı sil')
    response=pending.value
    assert response.status==200 and response.json()['deleted'] is True
    page.wait_for_timeout(1000)
    page.reload(wait_until='networkidle');page.wait_for_timeout(1200)
    assert personal()==before
    owner=credentials['id']
    assert re.fullmatch('[0-9a-f-]{36}',owner)
    query=f"select (select count(*) from auth.users where id='{owner}'),(select count(*) from auth.sessions where user_id='{owner}'),(select count(*) from app_private.cloud_versions where owner='{owner}'),(select count(*) from app_private.ranked_best where owner='{owner}');"
    status=subprocess.check_output(['docker','exec','supabase_db_sail-solve-gc29','psql','-U','postgres','-d','postgres','-At','-c',query],text=True).strip()
    assert status=='0|0|0|0' and not errors
    print(json.dumps({'result':'PASS','realAuthCloudClosure':True,'personalDataPreserved':True,
      'authUsers':0,'sessions':0,'cloudVersions':0,'leaderboardRows':0,'providerCalls':False,'jsErrors':[]}))
    browser.close()
'''
try:
    exec(prefix+extra,globals())
except Exception as error:
    # Playwright call logs may include typed credentials; never print them.
    raise SystemExit('Security Chrome flow FAIL: '+type(error).__name__) from None
