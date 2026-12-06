import json, os, re, threading, urllib.request, urllib.error
KEYF = os.path.expanduser("~/.gemini_key")
ST = {"text": None, "image": None, "status": "starting", "imgerr": ""}

def key():
    try: return open(KEYF).read().strip()
    except Exception: return ""

def api(path, body=None, timeout=60):
    req = urllib.request.Request(
        "https://generativelanguage.googleapis.com/v1beta/" + path,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Content-Type": "application/json", "x-goog-api-key": key()})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        raise RuntimeError("HTTP %s %s" % (e.code, e.read().decode()[:200]))

def ver(n):
    m = re.search(r"(\d+(?:\.\d+)?)", n)
    return float(m.group(1)) if m else 0

def boot():
    try:
        ms = api("models?pageSize=200").get("models", [])
    except Exception as e:
        ST["status"] = "model list failed: " + str(e)[:150]; return
    info = [(m["name"].split("/")[-1], m.get("supportedGenerationMethods", [])) for m in ms]
    bad = ("image", "tts", "live", "audio", "embed", "lite", "robotics", "computer")
    texts = [n for n, m in info if "generateContent" in m and "flash" in n and not any(b in n for b in bad)]
    texts.sort(key=lambda n: (ver(n), "preview" not in n), reverse=True)
    imgs = [n for n, m in info if "generateContent" in m and "image" in n and "tts" not in n]
    imgs.sort(key=lambda n: ver(n), reverse=True)
    imgs += [n for n, m in info if n.startswith("imagen") and "predict" in m]
    ST["image"] = imgs[0] if imgs else None
    for n in texts[:4]:
        try:
            api("models/%s:generateContent" % n, {"contents": [{"parts": [{"text": "Reply with OK"}]}]}, 30)
            ST["text"] = n; ST["status"] = "gemini ok"; break
        except Exception as e:
            ST["status"] = "text test failed on %s: %s" % (n, str(e)[:120])
    print("[plus] text model:", ST["text"], "| image model:", ST["image"], "|", ST["status"])

def gen_image(prompt):
    m = ST["image"]
    if not m: return None, "Your key has no image model"
    try:
        if m.startswith("imagen"):
            d = api("models/%s:predict" % m, {"instances": [{"prompt": prompt}], "parameters": {"sampleCount": 1}}, 120)
            return "image/png", d["predictions"][0]["bytesBase64Encoded"]
        d = api("models/%s:generateContent" % m, {"contents": [{"parts": [{"text": prompt}]}],
                "generationConfig": {"responseModalities": ["TEXT", "IMAGE"]}}, 120)
        for c in d.get("candidates", []):
            for p in c.get("content", {}).get("parts", []):
                i = p.get("inlineData") or p.get("inline_data")
                if i: return i.get("mimeType", "image/png"), i["data"]
        return None, "Model returned no image"
    except Exception as e:
        return None, str(e)[:200]

INJECT = r"""
<style>
#jp-orb{position:fixed;right:14px;bottom:130px;width:58px;height:58px;border-radius:50%;z-index:99998;display:flex;align-items:center;justify-content:center;font-size:26px;color:#fff;background:radial-gradient(circle at 35% 30%,#bfe3ff,#3b82f6 45%,#7c3aed);box-shadow:0 0 22px #3b82f6aa;touch-action:none;user-select:none}
#jp-panel{display:none;position:fixed;inset:0;z-index:99999;background:#000a;align-items:flex-end}
#jp-panel .jp-box{background:#0f1726;color:#f1f5f9;width:100%;max-height:88vh;overflow:auto;border-radius:22px 22px 0 0;padding:16px;box-sizing:border-box;font-family:sans-serif}
.jp-top{display:flex;justify-content:space-between;font-size:20px;margin-bottom:10px}
.jp-tabs{display:flex;gap:6px;margin-bottom:12px}
.jp-tabs button{flex:1;padding:10px 4px;border-radius:12px;border:0;background:#1e293b;color:#e2e8f0;font-size:14px}
.jp-tabs button.on{background:#2563eb;color:#fff}
.jp-tab{display:none}.jp-tab.on{display:block}
#jp-p{width:100%;box-sizing:border-box;min-height:80px;border-radius:12px;border:1px solid #475569;background:#fff;color:#111;padding:10px;font-size:16px}
.jp-go{width:100%;margin-top:8px;padding:12px;border:0;border-radius:12px;background:#2563eb;color:#fff;font-size:16px}
#jp-out a{display:block;margin-top:8px;color:#93c5fd}
.jp-fun button{display:block;width:100%;margin:6px 0;padding:12px;border-radius:12px;border:0;background:#1e293b;color:#f1f5f9;font-size:15px;text-align:left}
.jp-can li{margin:6px 0;line-height:1.35}
</style>
<div id="jp-orb">&#10024;</div>
<div id="jp-panel"><div class="jp-box">
<div class="jp-top"><b>Jarvis Studio</b><span id="jp-x">&#10005;</span></div>
<div class="jp-tabs"><button data-t="img" class="on">Create image</button><button data-t="can">Can / Can't</button><button data-t="fun">Fun</button></div>
<div id="jp-img" class="jp-tab on">
<textarea id="jp-p" placeholder="Describe the picture, e.g. a happy dog in Lagos at sunset"></textarea>
<button class="jp-go" id="jp-go">Create picture</button>
<div id="jp-st" style="font-size:12px;opacity:.7;margin-top:6px"></div>
<div id="jp-out" style="margin-top:10px"></div></div>
<div id="jp-can" class="jp-tab jp-can"><b>Jarvis can</b><ul>
<li>Chat in English and Nigerian Pidgin, jokes, roasts, advice</li>
<li>Look at photos you send (camera or gallery) and explain them</li>
<li>Create pictures from your description (Create image tab)</li>
<li>Live voice: talk, it replies by voice and listens again</li>
<li>Open apps and run your saved voice commands</li></ul>
<b>Jarvis can't (yet)</b><ul>
<li>Float over other apps: needs a native Android app, not built yet</li>
<li>See your screen without your explicit permission</li>
<li>Make videos or music</li>
<li>Access the internet if your network is off</li></ul></div>
<div id="jp-fun" class="jp-tab jp-fun">
<button data-q="Roast me properly, make am sweet">&#128293; Roast me</button>
<button data-q="Tell me a funny joke in Pidgin">&#128514; Pidgin joke</button>
<button data-q="Tell me a short interesting story">&#128214; Story time</button>
<button data-q="Give me a serious motivational advice">&#128170; Motivate me</button>
<button data-q="Teach me 5 new Pidgin phrases">&#127475;&#127468; Pidgin lesson</button>
<button data-q="Play 20 questions with me, I think of something">&#127918; Play a game</button></div>
</div></div>
<script>
(function(){
if(window.__jp)return;window.__jp=1;
function $(i){return document.getElementById(i)}
var orb=$('jp-orb'),pan=$('jp-panel');
function open(){pan.style.display='flex';fetch('/api/plus/status').then(function(r){return r.json()}).then(function(d){$('jp-st').textContent='Image model: '+(d.image||'none')+' | '+d.status}).catch(function(){})}
function close(){pan.style.display='none'}
$('jp-x').onclick=close;
pan.addEventListener('click',function(e){if(e.target===pan)close()});
var sx,sy,ox,oy,moved=false;
orb.addEventListener('pointerdown',function(e){orb.setPointerCapture(e.pointerId);sx=e.clientX;sy=e.clientY;var r=orb.getBoundingClientRect();ox=r.left;oy=r.top;moved=false});
orb.addEventListener('pointermove',function(e){if(sx==null)return;var dx=e.clientX-sx,dy=e.clientY-sy;if(Math.abs(dx)+Math.abs(dy)>6)moved=true;if(moved){orb.style.left=(ox+dx)+'px';orb.style.top=(oy+dy)+'px';orb.style.right='auto';orb.style.bottom='auto'}});
orb.addEventListener('pointerup',function(){sx=null;if(!moved)open()});
document.querySelectorAll('.jp-tabs button').forEach(function(b){b.onclick=function(){
document.querySelectorAll('.jp-tabs button').forEach(function(x){x.classList.remove('on')});b.classList.add('on');
document.querySelectorAll('.jp-tab').forEach(function(x){x.classList.remove('on')});$('jp-'+b.dataset.t).classList.add('on')}});
$('jp-go').onclick=function(){var p=$('jp-p').value.trim();if(!p)return;var out=$('jp-out');out.textContent='Creating... please wait';
fetch('/api/plus/image',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({prompt:p})}).then(function(r){return r.json()}).then(function(d){
if(d.data){out.innerHTML='';var im=new Image();im.src='data:'+d.mime+';base64,'+d.data;im.style.cssText='width:100%;border-radius:14px';out.appendChild(im);var a=document.createElement('a');a.href=im.src;a.download='jarvis.png';a.textContent='Save picture';out.appendChild(a)}
else out.textContent='Could not create: '+d.error}).catch(function(e){out.textContent='Failed: '+e})};
document.querySelectorAll('.jp-fun button').forEach(function(b){b.onclick=function(){
var inp=document.querySelector('textarea[placeholder*="Ask"],input[placeholder*="Ask"]');close();if(!inp)return;
var proto=inp.tagName=='TEXTAREA'?HTMLTextAreaElement.prototype:HTMLInputElement.prototype;
Object.getOwnPropertyDescriptor(proto,'value').set.call(inp,b.dataset.q);inp.dispatchEvent(new Event('input',{bubbles:true}));inp.focus();
var s=document.querySelector('#send,#sendBtn,button[aria-label*="end" i],button[title*="end" i]');if(s)setTimeout(function(){s.click()},150)}});
setInterval(function(){if($('jp-side'))return;var all=document.querySelectorAll('*');
for(var i=0;i<all.length;i++){var e=all[i];if(e.children.length===0&&e.textContent.trim()==='Customize'&&e.id!=='jp-side'){
var row=e.parentElement;if(!row||!row.parentNode)continue;var c=row.cloneNode(true);c.id='jp-side';
var l=c.querySelectorAll('*');for(var j=0;j<l.length;j++){if(l[j].children.length===0&&l[j].textContent.trim()==='Customize')l[j].textContent='Jarvis Studio (images, fun, features)'}
c.onclick=function(ev){ev.stopPropagation();open()};row.parentNode.insertBefore(c,row.nextSibling);break}}},1500);
})();
</script>
"""

def install(g):
    threading.Thread(target=boot, daemon=True).start()
    lp = g["load_page"]
    def lp2(*a, **k):
        r = lp(*a, **k)
        try:
            b = isinstance(r, bytes)
            s = r.decode("utf-8") if b else r
            s = s.replace("</body>", INJECT + "</body>", 1) if "</body>" in s else s + INJECT
            return s.encode("utf-8") if b else s
        except Exception:
            return r
    g["load_page"] = lp2
    H = g["H"]; old_get = H.do_GET; old_post = H.do_POST
    def send(self, obj):
        body = json.dumps(obj).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        if self.path.split("?")[0] == "/api/plus/status": return send(self, ST)
        return old_get(self)
    def do_POST(self):
        if self.path.split("?")[0] == "/api/plus/image":
            try: p = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}").get("prompt", "")
            except Exception: p = ""
            mime, data = gen_image(p)
            return send(self, {"mime": mime, "data": data} if mime else {"error": data})
        return old_post(self)
    H.do_GET = do_GET; H.do_POST = do_POST
