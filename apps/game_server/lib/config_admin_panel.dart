import 'dart:convert';
import 'dart:io';

import 'package:backend_contracts/backend_contracts.dart';

import 'supabase_gateway.dart';

/// A deliberately local-only operator panel. Not an internet admin product.
/// No service credential enters HTML; GoTrue login uses the publishable key.
final class ConfigAdminPanel {
  ConfigAdminPanel(this.gateway, this.origin) {
    final local = Uri.parse(origin);
    final auth = Uri.parse(gateway.url);
    if (gateway.publishableKey.isEmpty ||
        gateway.publishableKey == gateway.serviceKey ||
        local.scheme != 'http' ||
        local.host != '127.0.0.1' ||
        !local.hasPort ||
        local.path.isNotEmpty ||
        local.hasQuery ||
        local.hasFragment ||
        local.userInfo.isNotEmpty ||
        auth.host.isEmpty ||
        auth.userInfo.isNotEmpty ||
        auth.hasQuery ||
        auth.hasFragment ||
        (auth.path.isNotEmpty && auth.path != '/') ||
        !(auth.scheme == 'https' ||
            (auth.scheme == 'http' && auth.host == '127.0.0.1'))) {
      throw ArgumentError('Local admin origin or Auth origin invalid');
    }
  }
  final SupabaseGateway gateway;
  final String origin;

  bool accepts(HttpRequest request) {
    final headerOrigin = request.headers.value('origin');
    return request.connectionInfo?.remoteAddress.isLoopback == true &&
        request.headers.value('host') == Uri.parse(origin).authority &&
        (headerOrigin == null || headerOrigin == origin) &&
        ![
          'forwarded',
          'x-forwarded-for',
          'x-forwarded-host',
          'x-forwarded-proto',
        ].any((h) => request.headers[h] != null);
  }

  Future<void> serve(HttpResponse response) async {
    final nonce = operationUuid().replaceAll('-', '');
    final auth = Uri.parse(gateway.url).origin;
    final bootstrap = jsonEncode({'url': auth, 'key': gateway.publishableKey})
        .replaceAll('<', r'\u003c')
        .replaceAll('>', r'\u003e')
        .replaceAll('&', r'\u0026')
        .replaceAll('\u2028', r'\u2028')
        .replaceAll('\u2029', r'\u2029');
    response.headers.contentType = ContentType.html;
    response.headers.set(
      'Content-Security-Policy',
      "default-src 'none'; script-src 'nonce-$nonce'; style-src 'nonce-$nonce'; "
          "connect-src 'self' $auth; base-uri 'none'; frame-ancestors 'none'; form-action 'none'",
    );
    response.headers.set('Referrer-Policy', 'no-referrer');
    response.headers.set('X-Frame-Options', 'DENY');
    response.write(
      _page
          .replaceAll('__NONCE__', nonce)
          .replaceFirst('__BOOTSTRAP__', bootstrap),
    );
    await response.close().timeout(const Duration(seconds: 5));
  }
}

const _page = r'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Sail &amp; Solve | Configuration</title><style nonce="__NONCE__">
*{box-sizing:border-box}body{font:15px system-ui,sans-serif;max-width:1000px;margin:32px auto;padding:0 18px;color:#173044;background:#f5f8fa}h1{font-size:25px}section{background:white;border:1px solid #d3dfe6;border-radius:8px;padding:18px;margin:14px 0}label{display:block;margin:8px 0}input,textarea,button{font:inherit;padding:8px;border:1px solid #98aebc;border-radius:5px}input,textarea{max-width:100%}textarea{width:100%;min-height:240px;font:13px monospace}button{cursor:pointer;background:#e6eef3;margin:4px}button:disabled{opacity:.45;cursor:default}pre{white-space:pre-wrap;overflow-wrap:anywhere;max-height:360px;overflow:auto;background:#f0f4f7;padding:10px}#status{min-height:24px;font-weight:600}[hidden]{display:none!important}.row{display:flex;flex-wrap:wrap;gap:8px;align-items:center}small{display:block;color:#4e6575}
</style></head><body><h1>Sail &amp; Solve — Remote configuration</h1><p>Local operator console. No price, balance, score, provider activation or account deletion action is exposed.</p>
<section id="login"><h2>Verified administrator login</h2><label>Email <input id="email" type="email" maxlength="254" autocomplete="username"></label><label>Password <input id="password" type="password" maxlength="256" autocomplete="current-password"></label><button id="signIn">Sign in</button><small>Access token is held only in this page. Reauthenticate for writes and financial review.</small></section>
<p id="status" role="status"></p>
<section id="console" hidden><div class="row"><strong id="role"></strong><button id="refresh">Refresh</button><button id="signOut">Sign out</button></div><h2>Published configuration</h2><pre id="active"></pre><h2>Draft</h2><textarea id="draft" spellcheck="false" aria-label="Configuration JSON" maxlength="8192"></textarea><div class="row"><button id="stage">Save draft</button><button id="publish">Publish saved draft</button></div><h2>Revision history</h2><pre id="history"></pre><label>Previous revision <input id="target" type="number" min="1" max="512"></label><button id="rollback">Republish old revision</button><small>Rollback creates a new revision; it never rewinds user data. Publication pauses only new operations; in-flight work can finish.</small></section>
<section id="content" hidden><h2>Publish verified remote pack</h2><p>Generate with the existing level tool; a new pack must have a new UUID and replayable certificates. Publication is immutable.</p><label>Pack JSON file <input type="file" id="packFile" accept="application/json,.json"></label><textarea id="pack" maxlength="120000" spellcheck="false" aria-label="Remote content package"></textarea><button id="publishPack">Validate and publish pack</button><pre id="packResult"></pre></section>
<section id="audit" hidden><h2>Read-only account and financial review</h2><label>Page after subject UUID (optional) <input id="cursor" maxlength="36"></label><button id="finance">Read 20 records</button><label>Exact subject UUID <input id="owner" maxlength="36"></label><button id="account">Read closure status</button><pre id="report"></pre><small>Never export or copy personal financial results into public evidence.</small></section>
<script nonce="__NONCE__">
'use strict';const auth=__BOOTSTRAP__;const $=id=>document.getElementById(id);let token=null,state=null,busy=false;
function status(s){$('status').textContent=s;}
function render(){const role=state?.role;const edit=role==='editor'||role==='publisher';$('login').hidden=!!token;$('console').hidden=!state;$('audit').hidden=role!=='auditor';$('content').hidden=role!=='publisher';$('publishPack').disabled=busy||role!=='publisher';$('role').textContent=role||'';$('stage').disabled=busy||!edit;$('publish').disabled=busy||role!=='publisher'||!state?.draft;$('rollback').disabled=busy||role!=='publisher';$('draft').readOnly=!edit||busy;for(const id of ['signIn','signOut','refresh','finance','account'])$(id).disabled=busy;}
async function request(url,options={}){const c=new AbortController();const timer=setTimeout(()=>c.abort(),10000);try{const r=await fetch(url,{...options,signal:c.signal,credentials:'omit',cache:'no-store',redirect:'error'});if(!r.ok){let code='request_failed';try{const b=await r.json();if(typeof b.error==='string'&&/^[a-z_]{1,50}$/.test(b.error))code=b.error;}catch(_){}throw Error(code);}return r;}finally{clearTimeout(timer);}}
async function api(action,args={}){if(!token)throw Error('authentication_required');const opts={headers:{Authorization:'Bearer '+token}};if(action){opts.method='POST';opts.headers['Content-Type']='application/json';opts.body=JSON.stringify({action,args});}return (await request('/v1/admin/config',opts)).json();}
function show(v){state=v;$('active').textContent=JSON.stringify(v.active,null,2);$('draft').value=JSON.stringify(v.draft||v.active.config,null,2);$('history').textContent=JSON.stringify(v.history,null,2);render();}
function clear(){token=null;state=null;$('password').value='';$('draft').value='';$('active').textContent='';$('history').textContent='';$('report').textContent='';$('pack').value='';$('packFile').value='';$('packResult').textContent='';$('cursor').value='';$('owner').value='';render();}
async function run(fn){if(busy)return;busy=true;render();status('Working…');try{await fn();status('Ready');}catch(e){const msg=String(e?.message||'request_failed');status(/^[a-z_]{1,50}$/.test(msg)?msg:'request_failed');if(['authentication_required','invalid_session','revoked_session','admin_forbidden','account_closed'].includes(msg))clear();}finally{busy=false;render();}}
$('signIn').onclick=()=>run(async()=>{const password=$('password').value;$('password').value='';const r=await request(auth.url+'/auth/v1/token?grant_type=password',{method:'POST',headers:{apikey:auth.key,'Content-Type':'application/json'},body:JSON.stringify({email:$('email').value.trim(),password})});const b=await r.json();if(typeof b.access_token!=='string'||b.access_token.length>8192)throw Error('invalid_session');token=b.access_token;try{show(await api());}catch(e){clear();throw e;}});
$('refresh').onclick=()=>run(async()=>show(await api()));
$('signOut').onclick=()=>run(async()=>{const old=token;clear();if(old)await request(auth.url+'/auth/v1/logout?scope=local',{method:'POST',headers:{apikey:auth.key,Authorization:'Bearer '+old}});});
function expected(){if(!state)throw Error('invalid_payload');return {expectedRevision:state.active.revision,expectedDraft:state.draftVersion};}
$('stage').onclick=()=>run(async()=>{let config;try{config=JSON.parse($('draft').value);}catch(_){throw Error('invalid_payload');}show(await api('stage',{...expected(),config}));});
$('publish').onclick=()=>{if(confirm('Publish the saved server draft? Unsaved text is NOT included.'))run(async()=>show(await api('publish',expected())));};
$('rollback').onclick=()=>{const targetRevision=Number($('target').value);if(!Number.isInteger(targetRevision)||targetRevision<1||targetRevision>512){status('invalid_payload');return;}if(confirm('Publish the selected old configuration as a NEW revision? Current draft will be cleared.'))run(async()=>show(await api('rollback',{...expected(),targetRevision})));};
$('finance').onclick=()=>run(async()=>{$('report').textContent='';$('report').textContent=JSON.stringify(await api('finance',{after:$('cursor').value.trim()||null}),null,2);});
$('account').onclick=()=>run(async()=>{$('report').textContent='';$('report').textContent=JSON.stringify(await api('account',{owner:$('owner').value.trim()}),null,2);});
$('packFile').onchange=()=>run(async()=>{const f=$('packFile').files[0];if(!f||f.size>120000)throw Error('invalid_payload');$('pack').value=await f.text();});
$('publishPack').onclick=()=>{if(!confirm('Validate and permanently publish this immutable content pack?'))return;run(async()=>{let pack;try{pack=JSON.parse($('pack').value);}catch(_){throw Error('invalid_payload');}const r=await request('/v1/admin/content',{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify({pack})});$('packResult').textContent=JSON.stringify(await r.json(),null,2);});};
window.addEventListener('pagehide',clear);render();
</script></body></html>''';
