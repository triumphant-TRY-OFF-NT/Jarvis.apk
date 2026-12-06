import re, time, base64, urllib.request, urllib.parse
import jarvis_plus as P
FAIL = [0]
IMG = re.compile(r"\b(make|create|generate|draw|paint|design)\b[^.?!]{0,40}\b(image|picture|pic|photo|drawing|logo|wallpaper|illustration)\b", re.I)
def pollinations(prompt):
    url = "https://image.pollinations.ai/prompt/" + urllib.parse.quote(prompt) + "?width=768&height=768&nologo=true"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=70) as r:
        mime = r.headers.get("Content-Type", "image/jpeg").split(";")[0]
        return mime, base64.b64encode(r.read()).decode()
def make_image(prompt):
    if time.time() > FAIL[0]:
        mime, data = P.gen_image(prompt)
        if mime: return mime, data
        if "429" in str(data) or "quota" in str(data).lower(): FAIL[0] = time.time() + 1800
    try: return pollinations(prompt)
    except Exception: return None, None
def install(g):
    oh = g.get("handle_chat")
    if oh:
        def handle_chat(data):
            d2 = data; img = None
            try:
                text = (data.get("text") or "").strip()
                if text and not data.get("image") and IMG.search(text) and not re.match(r"\s*(how|why|what|where|when)\b", text, re.I):
                    prompt = (text.split(" of ", 1)[1] if " of " in text else text).strip(" .?!") or text
                    mime, b64 = make_image(prompt)
                    d2 = dict(data)
                    if b64:
                        img = {"mime": mime, "data": b64}
                        d2["text"] = "(The user asked: " + text + ". Their picture is being shown right now. Reply with ONE short fun sentence saying it is ready, in the same language they used. Never say you cannot make images.)"
                    else:
                        d2["text"] = "(The user asked: " + text + ". The picture failed because of a network or quota problem. Say that briefly and tell them to try again in a bit.)"
            except Exception as e:
                print("plus8 image skipped:", e); d2 = data; img = None
            r = oh(d2)
            if img and isinstance(r, dict): r["jv_image"] = img
            return r
        g["handle_chat"] = handle_chat
    lp = g["load_page"]
    def lp2(*a, **k):
        r = lp(*a, **k)
        try:
            b = isinstance(r, bytes); s = r.decode("utf-8") if b else r
            s = s.replace("</body>", BLOCK + "</body>", 1) if "</body>" in s else s + BLOCK
            return s.encode("utf-8") if b else s
        except Exception: return r
    g["load_page"] = lp2
BLOCK = r"""
<style id="jv8-css">
#jv7-chips{display:none!important}
.jv8-bar{display:flex;gap:4px;margin:8px 0 2px;align-items:center}
.jv8-bar button{width:38px!important;height:38px!important;min-width:0!important;padding:0!important;border:0!important;border-radius:50%!important;background:transparent!important;color:inherit!important;opacity:.7;display:flex!important;align-items:center;justify-content:center;box-shadow:none!important}
.jv8-bar button.on{opacity:1;color:#60a5fa!important}
.jv8-bar svg{width:20px;height:20px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
.jv8-img{display:block;width:100%;max-width:420px;border-radius:14px;margin-top:10px}
#jv8-toast{position:fixed;left:50%;transform:translateX(-50%);bottom:110px;background:#1e293bf2;color:#fff;padding:10px 16px;border-radius:14px;z-index:99990;font-size:14px;display:none}
#jv8-more{display:none;position:fixed;top:0;left:0;right:0;bottom:0;z-index:99990;background:#0b1220;color:#f1f5f9;font-family:sans-serif;overflow:auto}
#jv8-more .h{display:flex;align-items:center;gap:14px;padding:16px;font-size:20px}
#jv8-more button.f{display:block;width:calc(100% - 32px);margin:8px 16px;padding:16px;border-radius:14px;border:0;background:#1e293b;color:#f1f5f9;font-size:16px;text-align:left}
</style>
<script>
(function(){
if(window.__jp8)return;window.__jp8=1;
function $(i){return document.getElementById(i)}
window.__jv8bar=function(e){bar(e)};var IC={
spk:"<svg viewBox='0 0 24 24'><path d='M4 9v6h4l5 4V5L8 9z'/><path d='M16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11'/></svg>",
cp:"<svg viewBox='0 0 24 24'><rect x='9' y='9' width='11' height='11' rx='2'/><path d='M5 15V6a2 2 0 0 1 2-2h8'/></svg>",
up:"<svg viewBox='0 0 24 24'><path d='M7 11v9H4v-9zM7 11l4-8c2 0 3 1.2 2.4 3.2L12.8 10H19a2 2 0 0 1 2 2.4l-1.3 6A2 2 0 0 1 17.7 20H7'/></svg>",
dn:"<svg viewBox='0 0 24 24'><g transform='rotate(180 12 12)'><path d='M7 11v9H4v-9zM7 11l4-8c2 0 3 1.2 2.4 3.2L12.8 10H19a2 2 0 0 1 2 2.4l-1.3 6A2 2 0 0 1 17.7 20H7'/></g></svg>",
sh:"<svg viewBox='0 0 24 24'><path d='M12 15V3M8 7l4-4 4 4'/><path d='M5 12v7h14v-7'/></svg>"};
function toast(t){var e=$('jv8-toast');if(!e){e=document.createElement('div');e.id='jv8-toast';document.body.appendChild(e)}e.textContent=t;e.style.display='block';clearTimeout(e._t);e._t=setTimeout(function(){e.style.display='none'},1800)}
function txt(el){var c=el.cloneNode(true);c.querySelectorAll('.jv8-bar,img').forEach(function(x){x.remove()});return c.textContent.trim()}
function bar(el){
var b=document.createElement('div');b.className='jv8-bar';var u,d;
function mk(k,tip,fn){var x=document.createElement('button');x.innerHTML=IC[k];x.title=tip;x.setAttribute('aria-label',tip);x.onclick=function(ev){ev.stopPropagation();fn(x)};b.appendChild(x);return x}
u=mk('up','Good job',function(x){x.classList.toggle('on');d.classList.remove('on');toast(x.classList.contains('on')?'Thanks! Marked as good job':'Removed')});
d=mk('dn','Bad job',function(x){x.classList.toggle('on');u.classList.remove('on');toast(x.classList.contains('on')?'Sorry about that. Marked as bad job':'Removed')});
mk('sh','Share',function(){var t=txt(el);if(navigator.share){navigator.share({text:t}).catch(function(){})}else{try{navigator.clipboard.writeText(t);toast('Copied')}catch(e){}}});
mk('cp','Copy',function(){var t=txt(el);try{navigator.clipboard.writeText(t);toast('Copied')}catch(e){toast('Could not copy')}});
mk('spk','Read aloud',function(){var t=txt(el);try{speechSynthesis.cancel();speechSynthesis.speak(new SpeechSynthesisUtterance(t))}catch(e){}});
el.appendChild(b)}
var SIG=null;
function findSig(){var all=document.querySelectorAll('*');
for(var i=0;i<all.length;i++){var q=all[i];if(q.children.length>0)continue;if(q.textContent.indexOf('How can I help you')<0)continue;
var a=q;for(var n=0;a&&n<5;n++,a=a.parentElement){var c=(typeof a.className==='string')?a.className.trim():'';
if(c&&a.tagName!=='BODY'&&a.tagName!=='HTML'){var tk=c.split(/\s+/).filter(function(t){return t.indexOf('jv')!==0});if(tk.length){SIG=tk;return}}}}}
function hasBg(e){var l=[e];if(e.firstElementChild)l.push(e.firstElementChild);
for(var i=0;i<l.length;i++){var bg=getComputedStyle(l[i]).backgroundColor;var m=bg.match(/rgba?\(([^)]+)\)/);if(m){var p=m[1].split(',');var al=p.length>3?parseFloat(p[3]):1;if(al>0.08)return true}}return false}
function scan(){if(!SIG)findSig();if(!SIG)return;
document.querySelectorAll('.'+SIG.join('.')).forEach(function(e){if(e.querySelector('.jv8-bar'))return;
if(e.closest('#jv-live-screen,#jp5-page,#jv8-more'))return;
var t=txt(e);if(t.length<10||/\.\.\.$/.test(t)||/^Fresh start/.test(t))return;
if(hasBg(e))return;bar(e)})}
function blue(){document.querySelectorAll('.jv7-live').forEach(function(b){
[['width','42px'],['height','42px'],['min-width','0'],['padding','0'],['border-radius','50%'],['background','linear-gradient(135deg,#3b82f6,#7c3aed)'],['box-shadow','0 0 16px #3b82f6aa'],['border','0'],['color','#fff']].forEach(function(x){b.style.setProperty(x[0],x[1],'important')})})}
function showImg(d){var best='';Object.keys(d).forEach(function(k){if(k!=='jv_image'&&typeof d[k]==='string'&&d[k].length>best.length)best=d[k]});
var snip=best.slice(0,20);
function go(n){var hit=null;if(snip){document.querySelectorAll('*').forEach(function(e){if(e.closest('#jp5-page,#jv8-more,#jv-live-screen'))return;
if(e.textContent.indexOf(snip)>-1){var deeper=false;for(var i=0;i<e.children.length;i++){if(e.children[i].textContent.indexOf(snip)>-1){deeper=true;break}}if(!deeper)hit=e}})}
if(hit){var im=new Image();im.className='jv8-img';im.src='data:'+d.jv_image.mime+';base64,'+d.jv_image.data;(hit.querySelector('.jv8-bar')?hit.insertBefore(im,hit.querySelector('.jv8-bar')):hit.appendChild(im));try{im.scrollIntoView({block:'nearest'})}catch(e){}}
else if(n<10)setTimeout(function(){go(n+1)},400);else toast('Picture ready but could not be placed. Use Create images.')}
go(0)}
var of=window.fetch;
window.fetch=function(u,o){var p=of.apply(this,arguments);
try{var url=String((u&&u.url)||u);if(o&&o.method==='POST'&&url.indexOf('/api/plus')<0){p.then(function(r){r.clone().json().then(function(d){if(d&&d.jv_image)showImg(d)}).catch(function(){})}).catch(function(){})}}catch(e){}
return p};
var mo=document.createElement('div');mo.id='jv8-more';
mo.innerHTML='<div class="h"><span id="jv8-mb" style="font-size:30px;padding:0 10px">\u2190</span><b>More tools</b></div><div id="jv8-ml"></div>';
document.body.appendChild(mo);$('jv8-mb').onclick=function(){mo.style.display='none'};
[['\u270D\uFE0F','Writing tools',3],['\uD83D\uDCDD','Notes',4],['\u2705','Tasks',5],['\u23F1\uFE0F','Timer',6],['\uD83C\uDF89','Fun',7],['\u2139\uFE0F','What Jarvis can do',8]].forEach(function(it){
var b=document.createElement('button');b.className='f';b.textContent=it[0]+'  '+it[1];b.onclick=function(){if(window.__jp5open)window.__jp5open(it[2])};$('jv8-ml').appendChild(b)});
function side(){var r2=$('jp5-r2');if(!r2||$('jv8-rm'))return;var c=r2.cloneNode(true);c.id='jv8-rm';
c.querySelectorAll('*').forEach(function(l){if(l.children.length===0&&l.textContent.indexOf('Translate')>-1)l.textContent='\uD83E\uDDF0  More tools'});
c.onclick=function(ev){ev.stopPropagation();mo.style.display='block'};r2.parentNode.insertBefore(c,r2.nextSibling)}
setInterval(function(){try{blue();side()}catch(e){}},1200);
})();
</script>
"""
