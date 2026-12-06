"""Local GC39 real Auth/admin smoke. Credentials stay in ignored fixture files."""
import json
from pathlib import Path
from playwright.sync_api import sync_playwright, expect

OUT = Path('docs/verification/gc39')
fixture = json.loads(Path('.local/gc39-admin-fixture.json').read_text())

def login(browser, role):
    page = browser.new_page()
    page.on('dialog', lambda d: d.accept())
    page.goto('http://127.0.0.1:8088/admin/config')
    user = fixture['users'][role]
    page.locator('#email').fill(user['email'])
    page.locator('#password').fill(user['password'])
    page.locator('#signIn').click()
    expected = 'admin_forbidden' if role == 'outsider' else 'Ready'
    expect(page.locator("#status")).to_have_text(expected)
    assert page.locator('#password').input_value() == ''
    assert page.evaluate('localStorage.length') == 0
    return page

def action(page, selector, expected='Ready'):
    page.locator(selector).click()
    expect(page.locator("#status")).to_have_text(expected)

def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=r'C:\Program Files\Google\Chrome\Application\chrome.exe', headless=True)
        for role in ['viewer', 'editor', 'auditor', 'outsider']:
            page = login(browser, role)
            if role != 'outsider':
                assert page.locator('#stage').is_disabled() == (role != 'editor')
                assert page.locator('#publish').is_disabled()
            if role == 'auditor':
                action(page, '#finance')
                report = json.loads(page.locator('#report').inner_text())
                assert len(report['rows']) <= 20
            page.close()
        a, b = login(browser, 'publisher'), login(browser, 'publisher')
        original = json.loads(a.locator('#active').inner_text())
        config = dict(original['config'], announcementEn='GC39 local verified announcement', announcementTr='GC39 yerel duyuru')
        a.locator('#draft').fill(json.dumps(config))
        action(a, '#stage')
        action(b, '#stage', 'revision_conflict')
        action(a, '#publish')
        published = json.loads(a.locator('#active').inner_text())['revision']
        a.locator('#target').fill(str(original['revision']))
        action(a, '#rollback')
        assert json.loads(a.locator('#active').inner_text())['revision'] > published
        a.locator('#packFile').set_input_files(str(Path('.local/gc39-pack.json').resolve()))
        expect(a.locator("#pack")).not_to_have_value("")
        expect(a.locator("#status")).to_have_text("Ready")
        action(a, '#publishPack')
        assert fixture['packId'] in a.locator('#packResult').inner_text()
        # Prove editor can stage but cannot publish, and leave a nonempty draft for restart/restore.
        editor = login(browser, 'editor')
        action(editor, '#stage')
        assert editor.locator('#publish').is_disabled()
        OUT.joinpath('chrome-admin.json').write_text(json.dumps({
            'result':'PASS', 'realAuthLogin':True, 'roles':['viewer','editor','publisher','auditor'],
            'unauthorizedDenied':True,'staleDraftConflict':True,'publishRollbackNewRevision':True,
            'realCliPackUpload':True,'packId':fixture['packId'], 'readonlyAuditor':True,
            'noTokenStorage':True,'nonEmptyDraft':True},indent=2))
        browser.close()
    print('PASS: real Chrome Auth, roles, CAS conflict, publish/rollback, certified pack upload, readonly auditor.')

if __name__ == '__main__':
    main()
