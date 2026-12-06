PAGE = r"""<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><link rel="manifest" href="/manifest.webmanifest"><meta name="theme-color" content="#0b1220"><title>Jarvis app check</title>
<style>body{font-family:sans-serif;background:#0b1220;color:#f1f5f9;padding:18px;line-height:1.6}.ok{color:#4ade80;font-weight:bold}.no{color:#f87171;font-weight:bold}button{width:100%;padding:16px;border:0;border-radius:12px;background:#2563eb;color:#fff;font-size:17px;margin:12px 0}</style></head><body>
<h2>Jarvis app check</h2><div id="o">Checking...</div><button id="b" style="display:none">Install Jarvis now</button>
<script>
var o=document.getElementById('o'),res={},dp=null;
function show(){var h='';Object.keys(res).forEach(function(k){h+='<div>'+(res[k][0]?'<span class="ok">YES</span>':'<span class="no">NO</span>')+' '+k+(res[k][1]?' ('+res[k][1]+')':'')+'</div>'});o.innerHTML=h}
function set(k,v,n){res[k]=[v,n||''];show()}
set('Secure page (localhost)',window.isSecureContext);
set('Opened as installed app',window.matchMedia('(display-mode: standalone)').matches);
window.addEventListener('beforeinstallprompt',function(e){e.preventDefault();dp=e;set('Chrome says it can install this app',true);var b=document.getElementById('b');b.style.display='block';b.onclick=function(){dp.prompt()}});
window.addEventListener('appinstalled',function(){set('Installed',true)});
fetch('/manifest.webmanifest').then(function(r){return r.json()}).then(function(m){set('Manifest loads',true,m.display)}).catch(function(e){set('Manifest loads',false,String(e))});
['/icon-192.png','/icon-512.png'].forEach(function(u){var i=new Image();i.onload=function(){set('Icon '+u,true,i.width+'x'+i.height)};i.onerror=function(){set('Icon '+u,false)};i.src=u});
if('serviceWorker' in navigator){navigator.serviceWorker.register('/sw.js').then(function(){set('Helper file registered',true);return navigator.serviceWorker.ready}).then(function(){set('Helper file active',true)}).catch(function(e){set('Helper file registered',false,String(e))})}else set('Helper file supported',false);
setTimeout(function(){if(!dp)set('Chrome says it can install this app',false,'no install offer after 9 seconds')},9000);
</script></body></html>"""
def install(g):
    H = g["H"]; og = H.do_GET
    def do_GET(self):
        if self.path.split("?")[0] == "/pwa-check":
            b = PAGE.encode("utf-8")
            self.send_response(200); self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(b))); self.send_header("Cache-Control", "no-cache")
            self.end_headers(); self.wfile.write(b); return
        return og(self)
    H.do_GET = do_GET
