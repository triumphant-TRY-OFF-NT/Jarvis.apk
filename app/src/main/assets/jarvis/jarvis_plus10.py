import json, os, re
import jarvis_plus3 as P3
MF = os.path.expanduser("~/jarvis_mood.txt")
MOODS = {
 "normal": "",
 "happy": "MOOD: super kind, warm, cheerful and encouraging. Lots of positive energy and a few emojis.",
 "playful": "MOOD: playful and silly. Tease the user lightly, joke a lot, use Pidgin banter and emojis.",
 "smug": "MOOD: smug, witty and sarcastic in a light, fun way. Confident and a bit cheeky.",
 "sad": "MOOD: gentle, soft and a little sad-sounding. Very empathetic, calm and comforting, short sentences.",
 "harsh": "MOOD: strict and harsh. Blunt, direct, no sugar-coating, firm tone, but still helpful.",
 "savage": "MOOD: savage. Roast the user hard with sharp funny comebacks and brutal honesty while still answering. Never use slurs or threats, and never joke about race, religion, disability or family.",
}
OWNER = ("OWNER RULE: TRY-OFF-NT is your creator and owner and you are fiercely loyal to him. If anyone insults, mocks or talks badly about TRY-OFF-NT, "
         "do not stay calm and polite: roast that person right back with sharp, funny, confident comebacks (in Pidgin if they use Pidgin), defend your creator, then move on. "
         "Keep roasts clever and playful: no slurs, no threats, nothing about race, religion, disability or family.")
SAFE = " If the user seems genuinely sad, scared or in danger, drop any harsh or savage act and be kind and supportive."
CUR = ["normal"]
try:
    m = open(MF).read().strip()
    if m in MOODS: CUR[0] = m
except Exception:
    pass
def chat_path():
    try:
        s = open(os.path.expanduser("~/jarvis_web.py")).read()
        j = s.index("class H("); k = s.index("handle_chat(", j)
        ms = re.findall("[\"'](/[A-Za-z0-9_/-]+)[\"']", s[max(j, k - 600):k])
        if ms: return ms[-1]
    except Exception:
        pass
    return "/chat"
_orig = P3.with_id
def with_id2(messages):
    m = _orig(messages)
    try:
        extra = OWNER + (" " + MOODS[CUR[0]] if MOODS.get(CUR[0]) else "") + SAFE
        if isinstance(m, list) and not any(isinstance(x, dict) and x.get("content") == extra for x in m):
            m = list(m); i = 0
            while i < len(m) and isinstance(m[i], dict) and m[i].get("role") == "system": i += 1
            m.insert(i, {"role": "system", "content": extra})
    except Exception:
        pass
    return m
BLOCK = r"""
<style id="jv10-css">
#jv10-vid{position:absolute;left:0;top:0;width:100%;height:100%;object-fit:cover;z-index:0;display:none;background:#000}
.jv10-cam #jv10-vid{display:block}
.jv10-cam #jv-live-stage{display:none!important}
.jv10-cam #jv-live-status,.jv10-cam #jv-live-hint,.jv10-cam #jv-live-transcript{text-shadow:0 1px 8px #000;color:#fff!important}
#jv10-flip{display:none;position:absolute;right:14px;top:calc(18px + env(safe-area-inset-top,0px));width:46px;height:46px;border-radius:50%;border:0;background:#ffffff33;color:#fff;z-index:6;align-items:center;justify-content:center;padding:0}
.jv10-cam #jv10-flip{display:flex}
#jv-live-controls{left:8px!important;right:66px!important;gap:8px!important}
#jv-live-controls .jv-live-control:not(#jv-live-mic){width:46px!important;height:46px!important}
#jv-live-controls [data-jvk="cam"].on{background:#3b82f6cc!important}
#jv-live-controls #jv-live-mic{width:92px!important;height:46px!important;border-radius:23px!important}
#jv-live-controls #jv-live-mic:after{border-radius:23px}
#jv10-mic{order:4;width:46px;height:46px;flex:none;border-radius:50%;border:0;background:#ffffff1c;color:#fff;display:flex;align-items:center;justify-content:center;padding:0}
#jv10-mic.off{background:#b91c1c99}
#jv7-x{right:8px!important;width:46px!important;height:46px!important;font-size:20px!important}
#jv10-mood{padding:10px 16px}
#jv10-mood small{display:block;opacity:.75;margin-bottom:6px;font-size:13px}
#jv10-mood button{font-size:24px;width:42px;height:42px;border-radius:50%;border:2px solid transparent;background:#8892a626;margin:0 4px 4px 0;padding:0}
#jv10-mood button.on{border-color:#60a5fa;background:#3b82f633}
#jv10-home{position:fixed;left:50%;top:36%;transform:translate(-50%,-50%);pointer-events:none;z-index:1;mix-blend-mode:multiply;display:none}
.jv10-light input::placeholder,.jv10-light textarea::placeholder{color:#475569!important}
</style>
<script>
(function(){
if(window.__jp10)return;window.__jp10=1;
var CHAT="__CHAT__";
function $(i){return document.getElementById(i)}
function post(u,b){return fetch(u,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(b)}).then(function(r){return r.json()})}
function toast(t){var e=$('jv8-toast');if(!e){e=document.createElement('div');e.id='jv8-toast';document.body.appendChild(e)}e.textContent=t;e.style.display='block';clearTimeout(e._t);e._t=setTimeout(function(){e.style.display='none'},2200)}
/* ---------- reply icon bars ---------- */
var REG=[];
function norm(s){return s.replace(/\s+/g,' ').trim()}
function locate(reply){var sn=norm(reply).slice(0,16);if(sn.length<8)return null;
var w=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT,null),n,hit=null;
while((n=w.nextNode())){var p=n.parentElement;if(!p)continue;var t=p.tagName;if(t==='SCRIPT'||t==='STYLE')continue;
if(p.closest('#jp5-page,#jv8-more,#jv-live-screen,#jv8-toast,.jv8-bar'))continue;
if(norm(n.nodeValue).indexOf(sn)>-1)hit=p}
if(!hit)return null;var L=norm(reply).length,cur=hit;
while(cur.parentElement&&cur.parentElement!==document.body){var pl=norm(cur.parentElement.textContent).length;if(pl<=L*1.06+8&&pl>=L*0.85)cur=cur.parentElement;else break}
return cur}
function attach(reply,n){var e=locate(reply);
if(e){if(!e.querySelector('.jv8-bar')&&window.__jv8bar)window.__jv8bar(e)}else if(n<12)setTimeout(function(){attach(reply,n+1)},500)}
function track(r){REG.push(r);if(REG.length>8)REG.shift();attach(r,0)}
setInterval(function(){REG.forEach(function(r){var e=locate(r);if(e&&!e.querySelector('.jv8-bar')&&window.__jv8bar)window.__jv8bar(e)})},3000);
/* ---------- live camera ---------- */
var camOn=false,stream=null,facing='environment',vid=null;
function frame(){if(!vid||!vid.videoWidth)return null;var s=Math.min(1,640/Math.max(vid.videoWidth,vid.videoHeight));var c=document.createElement('canvas');c.width=Math.round(vid.videoWidth*s);c.height=Math.round(vid.videoHeight*s);c.getContext('2d').drawImage(vid,0,0,c.width,c.height);return c.toDataURL('image/jpeg',0.65)}
function camUI(){var b=document.querySelector('#jv-live-controls [data-jvk="cam"]');if(b)b.classList.toggle('on',camOn)}
function camStart(){
if(!navigator.mediaDevices||!navigator.mediaDevices.getUserMedia){toast('Camera not available in this browser');return}
navigator.mediaDevices.getUserMedia({video:{facingMode:facing},audio:false}).then(function(s){
stream=s;var scr=$('jv-live-screen');
if(!vid){vid=document.createElement('video');vid.id='jv10-vid';vid.setAttribute('playsinline','');vid.muted=true;scr.insertBefore(vid,scr.firstChild)}
vid.srcObject=s;vid.play();camOn=true;scr.classList.add('jv10-cam');camUI()
}).catch(function(){toast('Camera blocked. Allow camera for localhost in Chrome site settings.')})}
function camStop(){if(stream){stream.getTracks().forEach(function(t){t.stop()});stream=null}camOn=false;var scr=$('jv-live-screen');if(scr)scr.classList.remove('jv10-cam');camUI()}
document.addEventListener('click',function(ev){var b=ev.target.closest&&ev.target.closest('#jv-live-controls [data-jvk="cam"]');if(!b)return;
ev.preventDefault();ev.stopImmediatePropagation();if(camOn)camStop();else camStart()},true);
/* ---------- fetch hook ---------- */
var of=window.fetch;
window.fetch=function(u,o){
var url=String((u&&u.url)||u),isChat=!!(o&&o.method==='POST'&&url.indexOf(CHAT)>-1&&url.indexOf('/api/plus')<0);
if(isChat&&camOn&&o.body){try{var b=JSON.parse(o.body);if(b&&b.text!==undefined&&!b.image){var f=frame();if(f){b.image=f;o=Object.assign({},o,{body:JSON.stringify(b)})}}}catch(e){}}
var p=of.call(this,u,o);
if(isChat){p.then(function(r){r.clone().json().then(function(d){var best='';Object.keys(d||{}).forEach(function(k){if(k!=='jv_image'&&typeof d[k]==='string'&&d[k].length>best.length)best=d[k]});if(best.length>5)track(best)}).catch(function(){})}).catch(function(){})}
return p};
/* ---------- live buttons ---------- */
var FLIP='<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M20 11a8 8 0 0 0-14-4M4 4v4h4M4 13a8 8 0 0 0 14 4M20 20v-4h-4"/></svg>';
var MICS='<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3"/></svg>';
function build(){var scr=$('jv-live-screen');if(!scr)return;
if(!$('jv10-flip')){var f=document.createElement('button');f.id='jv10-flip';f.innerHTML=FLIP;f.onclick=function(){facing=facing==='user'?'environment':'user';camStop();camStart()};scr.appendChild(f)}
var c=$('jv-live-controls');
if(c&&!$('jv10-mic')){var m=document.createElement('button');m.id='jv10-mic';m.innerHTML=MICS;m.onclick=function(){var p=$('jv-live-mic');if(p)p.click()};c.appendChild(m)}
var pl=$('jv-live-mic');if(pl&&$('jv10-mic'))$('jv10-mic').classList.toggle('off',pl.classList.contains('paused'));
if(camOn&&!scr.classList.contains('open'))camStop()}
/* ---------- mood picker ---------- */
var MOODS=[['normal','\uD83D\uDE42','Normal'],['happy','\uD83D\uDE03','Kind and happy'],['playful','\uD83D\uDE1C','Playful'],['smug','\uD83D\uDE0F','Smug and sarcastic'],['sad','\uD83D\uDE14','Gentle and soft'],['harsh','\uD83D\uDE20','Harsh'],['savage','\uD83D\uDE21','Savage roast']];
var cur='normal';
function paint(){document.querySelectorAll('#jv10-mb button').forEach(function(x){x.classList.toggle('on',x.dataset.m===cur)});MOODS.forEach(function(m){if(m[0]===cur&&$('jv10-ml'))$('jv10-ml').textContent='Mood: '+m[2]})}
function moodRow(){if($('jv10-mood'))return;var a=$('jv8-rm')||$('jp5-r2');if(!a||!a.parentNode)return;
var d=document.createElement('div');d.id='jv10-mood';d.innerHTML='<small id="jv10-ml">Mood</small><div id="jv10-mb"></div>';a.parentNode.insertBefore(d,a.nextSibling);
MOODS.forEach(function(m){var b=document.createElement('button');b.textContent=m[1];b.title=m[2];b.dataset.m=m[0];
b.onclick=function(ev){ev.stopPropagation();post('/api/plus10/mood',{mood:m[0]}).then(function(){cur=m[0];paint();toast('Mood: '+m[2])})};$('jv10-mb').appendChild(b)});
fetch('/api/plus10/mood').then(function(r){return r.json()}).then(function(d){cur=d.mood||'normal';paint()}).catch(function(){})}
/* ---------- contrast fixer + light-theme globe ---------- */
function rgba(c){var m=c&&c.match(/rgba?\(([^)]+)\)/);if(!m)return null;var p=m[1].split(',').map(parseFloat);return [p[0],p[1],p[2],p.length>3?p[3]:1]}
function lum(r,g,b){function f(v){v/=255;return v<=0.03928?v/12.92:Math.pow((v+0.055)/1.055,2.4)}return 0.2126*f(r)+0.7152*f(g)+0.0722*f(b)}
function effBg(e){while(e&&e.nodeType===1){var c=rgba(getComputedStyle(e).backgroundColor);if(c&&c[3]>0.5)return c;e=e.parentElement}return [255,255,255,1]}
function fix(e){var c=rgba(getComputedStyle(e).color);if(!c)return;var bg=effBg(e),l1=lum(c[0],c[1],c[2]),l2=lum(bg[0],bg[1],bg[2]);
var cr=(Math.max(l1,l2)+0.05)/(Math.min(l1,l2)+0.05);if(cr<3)e.style.setProperty('color',l2>0.45?'#0f172a':'#f8fafc','important')}
function contrast(){if(document.hidden)return;var bb=effBg(document.body);
document.documentElement.classList.toggle('jv10-light',lum(bb[0],bb[1],bb[2])>0.5);
var w=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT,null),n,seen=new Set();
while((n=w.nextNode())){var e=n.parentElement;if(!e||!n.nodeValue.trim()||seen.has(e))continue;seen.add(e);var t=e.tagName;
if(t==='SCRIPT'||t==='STYLE'||t==='OPTION')continue;if(e.closest('#jv-live-screen'))continue;fix(e)}
document.querySelectorAll('input,textarea').forEach(function(e){if(!e.closest('#jv-live-screen'))fix(e)})}
var hc=null,hx=null,pts=[],ay=0,tt=0;
(function(){var N=200;for(var i=0;i<N;i++){var y=1-(i/(N-1))*2,r=Math.sqrt(1-y*y),th=i*2.399963;pts.push([Math.cos(th)*r,y,Math.sin(th)*r])}})();
function rot(p,yy,ax){var x=p[0]*Math.cos(yy)+p[2]*Math.sin(yy),z=-p[0]*Math.sin(yy)+p[2]*Math.cos(yy),y=p[1];return [x,y*Math.cos(ax)-z*Math.sin(ax),y*Math.sin(ax)+z*Math.cos(ax)]}
function homeDraw(){requestAnimationFrame(homeDraw);
var light=document.documentElement.classList.contains('jv10-light');
if(!light||document.hidden){if(hc)hc.style.display='none';return}
var size=Math.round(Math.min(window.innerWidth*0.9,window.innerHeight*0.5));
if(!hc){hc=document.createElement('canvas');hc.id='jv10-home';document.body.appendChild(hc);hx=hc.getContext('2d')}
var dpr=Math.min(window.devicePixelRatio||1,2),px=Math.round(size*dpr);
if(hc.width!==px){hc.width=px;hc.height=px;hc.style.width=size+'px';hc.style.height=size+'px'}
hc.style.display='block';ay+=0.004;tt+=0.016;
var W=px,cx=W/2,R=W*0.32*(1+0.02*Math.sin(tt*1.5)),u,m,p,k;hx.clearRect(0,0,W,W);
var g=hx.createRadialGradient(cx,cx,0,cx,cx,R*1.4);g.addColorStop(0,'rgba(56,189,248,0.55)');g.addColorStop(0.4,'rgba(56,189,248,0.18)');g.addColorStop(1,'rgba(56,189,248,0)');hx.fillStyle=g;hx.fillRect(0,0,W,W);
hx.lineWidth=Math.max(1.2,W/380);hx.strokeStyle='rgba(30,100,220,0.55)';
for(m=0;m<6;m++){var L=m*Math.PI/6;hx.beginPath();for(u=0;u<=48;u++){var a=u/48*6.2832;p=rot([Math.sin(a)*Math.cos(L),Math.cos(a),Math.sin(a)*Math.sin(L)],ay,0.35);var sx=cx+p[0]*R,sy=cx-p[1]*R;u?hx.lineTo(sx,sy):hx.moveTo(sx,sy)}hx.stroke()}
var lats=[-0.7,-0.35,0,0.35,0.7];
for(k=0;k<lats.length;k++){var yy=lats[k],rd=Math.sqrt(1-yy*yy);hx.beginPath();for(u=0;u<=48;u++){var b=u/48*6.2832;p=rot([Math.cos(b)*rd,yy,Math.sin(b)*rd],ay,0.35);var tx=cx+p[0]*R,ty=cx-p[1]*R;u?hx.lineTo(tx,ty):hx.moveTo(tx,ty)}hx.stroke()}
for(k=0;k<pts.length;k++){p=rot(pts[k],ay,0.35);var dep=(p[2]+1)/2,s=W/140*(0.6+0.8*dep);hx.fillStyle='rgba(20,70,180,'+(0.25+0.6*dep)+')';hx.fillRect(cx+p[0]*R-s/2,cx-p[1]*R-s/2,s,s)}
var cg=hx.createRadialGradient(cx,cx,0,cx,cx,R*0.3);cg.addColorStop(0,'rgba(56,189,248,0.9)');cg.addColorStop(1,'rgba(56,189,248,0)');hx.fillStyle=cg;hx.fillRect(cx-R*0.3,cx-R*0.3,R*0.6,R*0.6)}
homeDraw();
setInterval(function(){try{build();moodRow()}catch(e){}},1200);
setInterval(function(){try{contrast()}catch(e){}},3000);
setTimeout(function(){try{contrast()}catch(e){}},800);
})();
</script>
"""
def install(g):
    P3.with_id = with_id2
    block = BLOCK.replace("__CHAT__", chat_path())
    lp = g["load_page"]
    def lp2(*a, **k):
        r = lp(*a, **k)
        try:
            b = isinstance(r, bytes); s = r.decode("utf-8") if b else r
            s = s.replace("</body>", block + "</body>", 1) if "</body>" in s else s + block
            return s.encode("utf-8") if b else s
        except Exception:
            return r
    g["load_page"] = lp2
    H = g["H"]; og = H.do_GET; op = H.do_POST
    def send(self, obj):
        body = json.dumps(obj).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        if self.path.split("?")[0] == "/api/plus10/mood": return send(self, {"mood": CUR[0]})
        return og(self)
    def do_POST(self):
        if self.path.split("?")[0] == "/api/plus10/mood":
            try: d = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
            except Exception: d = {}
            if d.get("mood") in MOODS:
                CUR[0] = d["mood"]
                try: open(MF, "w").write(CUR[0])
                except Exception: pass
            return send(self, {"mood": CUR[0]})
        return op(self)
    H.do_GET = do_GET; H.do_POST = do_POST
