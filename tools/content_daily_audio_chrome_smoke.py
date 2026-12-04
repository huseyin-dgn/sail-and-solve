"""Extends the existing genuine release-app smoke, using installed Playwright.
HTMLMediaElement instrumentation observes real play() results and advancing
media time. It does not disable autoplay restrictions or fake playback.
"""
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = (root / 'tools/progression_chrome_smoke.py').read_text(encoding='utf-8')
source = source.replace('127.0.0.1:8765', '127.0.0.1:8766')
instrumentation = r'''
    page.add_init_script("""() => {}""")
    page.add_init_script("""
      window.__audioProof=[];
      const original=HTMLMediaElement.prototype.play;
      HTMLMediaElement.prototype.play=function() {
        const media=this;
        const record={src:media.src,requested:true,played:false,maxTime:0,error:null};
        window.__audioProof.push(record);
        media.addEventListener('timeupdate',()=>record.maxTime=Math.max(record.maxTime,media.currentTime));
        const result=original.call(media);
        if(result && result.then) result.then(()=>{record.played=true;record.src=media.src;},
          e=>{record.error=String(e);});
        return result;
      };
    """)
'''
source = source.replace("    page.goto(", instrumentation + "    page.goto(", 1)
source = source.replace("    page.locator('flt-semantics-placeholder').evaluate", "    assert page.evaluate('window.__audioProof.length') == 0, 'Playback before first gesture'\n    page.locator('flt-semantics-placeholder').evaluate",1)
source = source.replace("    page.reload(wait_until='networkidle')", "    audio_before_reload=page.evaluate('window.__audioProof')\n    page.reload(wait_until='networkidle')")
addition = '''
    if page.locator('flt-semantics-placeholder').count():
        page.locator('flt-semantics-placeholder').evaluate('(e)=>e.click()')
        page.wait_for_timeout(600)
    # Actual persisted mission selection/progress and a real shared-ledger claim.
    rx('Oyuncu profili')
    click('Günlük görevler')
    assert 'UTC' in body(),body()
    data, player=saved()
    daily=data['dailyProfiles']['guest/'+data['profile']['id']]
    assert len(daily['missions'])==3
    before_claim=player['wallet']['balance']
    page.get_by_role('button',name='Ödülü al',exact=True).first.click()
    page.wait_for_timeout(500)
    data, player=saved()
    assert player['wallet']['balance']==before_claim+3
    assert any(r['source']=='dailyMission' and r['claimed'] for r in player['rewards'].values())
    # Navigate back through existing controls; no direct domain state mutation.
    click('Geri')
    click('Beta içerik')
    rx('^Beta bölüm 1')
    page.wait_for_timeout(1400)
    assert 'Beta bölüm' in body(),body()
    for turn in range(4):
        if 'Liman tamamlandı!' in body():break
        # The new basic lesson has three accessible cargo and exactly one
        # eligible ship, using the existing genuine automatic-send interaction.
        page.get_by_role('button',name=re.compile(r'Yüke dokun:')).first.click()
        page.wait_for_timeout(700)
    assert 'Liman tamamlandı!' in body(),body()
    data,player=saved()
    assert data['journeyProfiles']['guest/'+data['profile']['id']]['journey-beta-v1']['results']
    actual=[r for r in audio_before_reload if r['played'] and r['maxTime']>0]
    assert any('harbor' in r['src'] or 'sailing' in r['src'] for r in actual),audio_before_reload
    assert any(any(cue in r['src'] for cue in ['click','metal','select','win']) for r in actual),audio_before_reload
    assert not errors,errors
    print(json.dumps({'result':'PASS','dailyClaim':True,'newBetaWin':True,
      'audioPlayback':list({r['src']:r for r in actual}.values()),'physicalSoundQuality':'NOT_TESTED'},ensure_ascii=False))
'''
source = source.replace('    browser.close()', addition + '\n    browser.close()')
exec(compile(source, str(root / 'tools/progression_chrome_smoke.py'), 'exec'))
