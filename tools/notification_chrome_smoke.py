"""Actual Web settings: unsupported, defaults OFF, zero permission/push calls."""
import json
import re
from pathlib import Path
from playwright.sync_api import sync_playwright

root=Path(__file__).resolve().parents[1]
stage='launch'
try:
    with sync_playwright() as p:
        browser=p.chromium.launch(executable_path=r'C:\Program Files\Google\Chrome\Application\chrome.exe',headless=True)
        page=browser.new_page(viewport={'width':430,'height':1300},locale='tr-TR')
        errors=[];push_requests=[]
        page.on('pageerror',lambda e:errors.append(type(e).__name__))
        page.on('request',lambda r:push_requests.append('unexpected-provider-request') if any(x in r.url for x in ['fcmregistrations','firebaseinstallations','fcm.googleapis.com']) else None)
        page.add_init_script("""window.gc38Counts={permission:0,query:0,subscribe:0};
          if(window.Notification)Notification.requestPermission=()=>{gc38Counts.permission++;return Promise.resolve('denied');};
          if(navigator.permissions){const q=navigator.permissions.query.bind(navigator.permissions);navigator.permissions.query=(x)=>{if(x.name==='notifications')gc38Counts.query++;return q(x);};}
          if(window.PushManager)PushManager.prototype.subscribe=()=>{gc38Counts.subscribe++;return Promise.reject(new Error('unexpected push'));};""")
        def click(text):
            global stage
            stage=stage.split('/')[0]+'/'+text
            locator=page.get_by_role('button',name=re.compile(re.escape(text))).first
            for _ in range(8):
                box=locator.bounding_box() if locator.count() else None
                if box and 0<=box['y'] and box['y']+box['height']<=1300:break
                page.mouse.move(215,650)
                page.mouse.wheel(0,400);page.wait_for_timeout(150)
            # Flutter's semantics control is the accessible UI action. Native
            # pointer hit tests can be clipped by the existing voyage canvas.
            locator.evaluate('(e)=>e.click()');page.wait_for_timeout(350)
        for attempt in range(2):
            stage='settings-'+str(attempt)
            if attempt==0:page.goto('http://127.0.0.1:8767',wait_until='networkidle')
            else:page.reload(wait_until='networkidle')
            page.wait_for_timeout(1300)
            if page.locator('flt-semantics-placeholder').count():page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')
            if page.get_by_role('button',name='Misafir olarak devam et',exact=True).count():click('Misafir olarak devam et')
            if page.get_by_role('button',name='Atla',exact=True).count():click('Atla')
            click('Ayarlar');click('Bildirimler')
            assert 'Bu platform veya yapılandırmada kullanılamıyor.' in page.locator('body').aria_snapshot()
            refresh=page.get_by_role('button',name='Durumu yenile',exact=True)
            for _ in range(8):
                if refresh.count():break
                page.mouse.move(215,650)
                page.mouse.wheel(0,400);page.wait_for_timeout(150)
            click('Durumu yenile')
            enable=page.get_by_role('button',name='Etkinleştir',exact=True)
            assert enable.count() and enable.is_disabled()
            counts=page.evaluate('gc38Counts');assert counts=={'permission':0,'query':0,'subscribe':0}
            assert not push_requests and not errors
        result={'result':'PASS','actualChromeWebSettings':True,'unsupportedExplicit':True,'enableDisabled':True,
                'reloadVerified':True,'permissionRequests':0,'permissionQueries':0,'pushSubscriptions':0,'fcmOrInstallationRequests':0,'jsErrors':0,'storageInjection':False}
        (root/'docs/verification/gc38/chrome-result.json').write_bytes(json.dumps(result,indent=2).encode())
        print(json.dumps(result));browser.close()
except Exception as error:
    raise SystemExit('Notification Chrome NOT_COMPLETED: '+stage+' / '+type(error).__name__) from None
