import os, re, json, time, base64, urllib.request, urllib.parse
HM = os.path.expanduser("~"); DIR = HM + "/jarvis_images"
STYLES = {"none": "", "realistic": ", ultra realistic photo, natural lighting, sharp focus, high detail",
 "anime": ", anime style, vibrant colors, detailed illustration", "cartoon": ", fun cartoon style, bold outlines, bright colors",
 "3d": ", 3D render, Pixar style, soft lighting, high detail", "watercolor": ", watercolor painting, soft brush strokes",
 "pixel": ", pixel art, 16-bit retro game style", "logo": ", clean minimal vector logo design, flat colors, white background"}
SIZES = {"square": (1024, 1024), "portrait": (768, 1344), "landscape": (1344, 768)}
NAME = re.compile(r"^jv_\d+\.(jpg|png)$")
def save_bytes(data, ext):
    os.makedirs(DIR, exist_ok=True)
    name = "jv_%d.%s" % (int(time.time() * 1000), ext)
    open(DIR + "/" + name, "wb").write(data)
    saved = False; dl = HM + "/storage/downloads"
    if os.path.isdir(dl):
        try:
            os.makedirs(dl + "/Jarvis", exist_ok=True); open(dl + "/Jarvis/" + name, "wb").write(data); saved = True
        except Exception: pass
    return name, saved
def make(d):
    prompt = (d.get("prompt") or "").strip()[:600]
    if not prompt: return {"error": "Type what you want first"}
    w, h = SIZES.get(d.get("size"), SIZES["square"]); full = prompt + STYLES.get(d.get("style"), "")
    data = None; ext = "jpg"; err = ""
    if d.get("gemini"):
        try:
            import jarvis_plus as P
            mime, b64 = P.gen_image(full)
            if mime: data = base64.b64decode(b64); ext = "png" if "png" in mime else "jpg"
            else: err = str(b64)[:120]
        except Exception as e: err = str(e)[:120]
    if data is None:
        for model in ("flux", "turbo"):
            try:
                url = "https://image.pollinations.ai/prompt/%s?width=%d&height=%d&seed=%d&model=%s" % (urllib.parse.quote(full), w, h, int(time.time()) % 1000000, model)
                with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"}), timeout=90) as r: b = r.read()
                if b[:2] == b"\xff\xd8" or b[:4] == b"\x89PNG":
                    data = b; ext = "png" if b[:4] == b"\x89PNG" else "jpg"; break
                err = "not an image"
            except Exception as e: err = str(e)[:120]
    if data is None: return {"error": "Could not create the picture (" + err + "). Check your internet and try again."}
    name, saved = save_bytes(data, ext)
    return {"url": "/jv-img/" + name, "name": name, "saved": saved}
BLOCK = r"""
<style id="jv14-css">
#jv14{display:none;position:fixed;top:0;left:0;right:0;bottom:0;z-index:100001;background:#0b1220;color:#f1f5f9;font-family:sans-serif;overflow:auto}
#jv14 .h{display:flex;align-items:center;gap:14px;padding:16px;font-size:20px;position:sticky;top:0;background:#0b1220;z-index:2}
#jv14 .c{padding:0 16px 70px}
#jv14 textarea{width:100%;box-sizing:border-box;padding:12px;border-radius:12px;border:1px solid #475569;background:#fff;color:#111;font-size:16px}
#jv14 .row{display:flex;flex-wrap:wrap;gap:8px;margin:10px 0}
#jv14 .chip{padding:9px 14px;border-radius:18px;border:1px solid #ffffff2a;background:#1e293b;color:#f1f5f9;font-size:14px}
#jv14 .chip.on{background:#2563eb;border-color:#2563eb}
#jv14 .go{width:100%;padding:14px;border:0;border-radius:12px;background:#2563eb;color:#fff;font-size:16px;margin-top:8px}
#jv14 .sm{padding:10px 14px;border:0;border-radius:10px;background:#334155;color:#fff;margin:6px 6px 0 0;font-size:14px}
#jv14 img.big{width:100%;border-radius:14px;margin-top:12px}
#jv14 .grid{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin-top:8px}
#jv14 .grid img{width:100%;aspect-ratio:1;object-fit:cover;border-radius:8px}
#jv14 .msg{background:#1e293b;border-radius:12px;padding:12px;margin-top:10px;white-space:pre-wrap}
</style>
<script>
(function(){
if(window.__jp14)return;window.__jp14=1;
function $(i){return document.getElementById(i)}
function post(u,b){return fetch(u,{method:'POST',headers:{'Content-Type':'application/json','X-Jarvis':'1'},body:JSON.stringify(b)}).then(function(r){return r.json()})}
var STY=[['none','None'],['realistic','Realistic'],['anime','Anime'],['cartoon','Cartoon'],['3d','3D'],['watercolor','Watercolor'],['pixel','Pixel art'],['logo','Logo']];
var SZ=[['square','Square'],['portrait','Portrait'],['landscape','Landscape']];
var sty='none',sz='square',lastName=null;
var pg=document.createElement('div');pg.id='jv14';
pg.innerHTML='<div class="h"><span id="jv14b" style="font-size:30px;padding:0 10px">\u2190</span><b>\uD83C\uDFA8 Image studio</b></div><div class="c">'
+'<textarea id="jv14p" rows="3" placeholder="Describe the picture..."></textarea>'
+'<div class="row"><button class="sm" id="jv14i">\u2728 Improve my prompt</button></div>'
+'<b>Style</b><div class="row" id="jv14s"></div><b>Size</b><div class="row" id="jv14z"></div>'
+'<label style="font-size:14px"><input type="checkbox" id="jv14g" style="width:auto"> Try Gemini first (needs image quota)</label>'
+'<button class="go" id="jv14go">Create picture</button><div id="jv14o"></div>'
+'<h3>Your pictures</h3><div class="grid" id="jv14gal"></div></div>';
document.body.appendChild(pg);
function chips(id,arr,get,set){var el=$(id);el.innerHTML='';arr.forEach(function(a){var b=document.createElement('button');b.className='chip'+(get()===a[0]?' on':'');b.textContent=a[1];b.onclick=function(){set(a[0]);chips(id,arr,get,set)};el.appendChild(b)})}
function msg(t){var o=$('jv14o');o.innerHTML='<div class="msg"></div>';o.firstChild.textContent=t}
function btn(o,t,fn){var b=document.createElement('button');b.className='sm';b.textContent=t;b.onclick=fn;o.appendChild(b)}
function loadGal(){fetch('/api/plus14/gallery').then(function(r){return r.json()}).then(function(d){var g=$('jv14gal');g.innerHTML='';(d.files||[]).forEach(function(n){var im=new Image();im.src='/jv-img/'+n;im.onclick=function(){showImg('/jv-img/'+n,n);window.scrollTo(0,0);pg.scrollTop=0};g.appendChild(im)});if(!(d.files||[]).length)g.innerHTML='<div class="msg" style="grid-column:1/4">No pictures yet</div>'}).catch(function(){})}
function showImg(url,name){lastName=name;var o=$('jv14o');o.innerHTML='';var im=new Image();im.className='big';im.src=url;o.appendChild(im);
var a=document.createElement('a');a.href=url;a.download=name;a.className='sm';a.textContent='Save';a.style.cssText='display:inline-block;text-decoration:none';o.appendChild(a);
btn(o,'Share',function(){fetch(url).then(function(r){return r.blob()}).then(function(b){var f=new File([b],name,{type:b.type});if(navigator.canShare&&navigator.canShare({files:[f]}))navigator.share({files:[f]});else msg('Sharing is not available here. Use Save.')}).catch(function(){msg('Could not share')})});
btn(o,'New version',function(){$('jv14go').click()});
btn(o,'Copy prompt',function(){try{navigator.clipboard.writeText($('jv14p').value)}catch(e){}});
btn(o,'Delete',function(){post('/api/plus14/del',{name:name}).then(function(){o.innerHTML='';loadGal()})})}
$('jv14go').onclick=function(){var p=$('jv14p').value.trim();if(!p){msg('Type what you want first');return}
var go=$('jv14go');go.disabled=true;go.textContent='Creating... up to a minute';msg('Creating your picture...');
post('/api/plus14/make',{prompt:p,style:sty,size:sz,gemini:$('jv14g').checked}).then(function(d){go.disabled=false;go.textContent='Create picture';
if(d.url){showImg(d.url,d.name);if(d.saved){var n=document.createElement('div');n.className='msg';n.textContent='Also saved in Downloads/Jarvis';$('jv14o').appendChild(n)}loadGal()}else msg(d.error||'Failed')}).catch(function(e){go.disabled=false;go.textContent='Create picture';msg('Failed: '+e)})};
$('jv14i').onclick=function(){var p=$('jv14p').value.trim();if(!p){msg('Type a short idea first');return}msg('Improving your prompt...');
post('/api/plus2/tool',{kind:'improve',text:'Rewrite this as one detailed image-generation prompt in English, under 60 words. Return only the prompt:\n'+p}).then(function(d){if(d.text){$('jv14p').value=d.text.replace(/^["\s]+|["\s]+$/g,'');msg('Prompt improved. Tap Create picture.')}else msg('Gemini is busy, so I kept your prompt.')}).catch(function(){msg('Could not improve it')})};
$('jv14b').onclick=function(){pg.style.display='none'};
chips('jv14s',STY,function(){return sty},function(v){sty=v});chips('jv14z',SZ,function(){return sz},function(v){sz=v});
function openStudio(){pg.style.display='block';loadGal()}
document.addEventListener('click',function(ev){var r=ev.target.closest&&ev.target.closest('#jp5-r0');if(!r)return;ev.preventDefault();ev.stopImmediatePropagation();openStudio()},true);
})();
</script>
"""
def install(g):
    lp = g["load_page"]
    def lp2(*a, **k):
        r = lp(*a, **k)
        try:
            b = isinstance(r, bytes); s = r.decode("utf-8") if b else r
            s = s.replace("</body>", BLOCK + "</body>", 1) if "</body>" in s else s + BLOCK
            return s.encode("utf-8") if b else s
        except Exception: return r
    g["load_page"] = lp2
    H = g["H"]; og = H.do_GET; op = H.do_POST
    def send(self, code, ct, body):
        self.send_response(code); self.send_header("Content-Type", ct)
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        p = self.path.split("?")[0]
        if p.startswith("/jv-img/"):
            n = p[8:]
            if NAME.match(n) and os.path.exists(DIR + "/" + n):
                return send(self, 200, "image/png" if n.endswith(".png") else "image/jpeg", open(DIR + "/" + n, "rb").read())
            return send(self, 404, "text/plain", b"not found")
        if p == "/api/plus14/gallery":
            try: fs = sorted([f for f in os.listdir(DIR) if NAME.match(f)], reverse=True)[:30]
            except Exception: fs = []
            return send(self, 200, "application/json", json.dumps({"files": fs}).encode())
        return og(self)
    def do_POST(self):
        p = self.path.split("?")[0]
        if p in ("/api/plus14/make", "/api/plus14/del"):
            if self.headers.get("Host", "") not in ("localhost:8765", "127.0.0.1:8765") or self.headers.get("X-Jarvis") != "1":
                return send(self, 403, "application/json", b'{"error":"Not allowed"}')
            try: d = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
            except Exception: d = {}
            if p.endswith("/make"): out = make(d)
            else:
                n = str(d.get("name", ""))
                if NAME.match(n):
                    try: os.remove(DIR + "/" + n)
                    except Exception: pass
                out = {"ok": True}
            return send(self, 200, "application/json", json.dumps(out).encode())
        return op(self)
    H.do_GET = do_GET; H.do_POST = do_POST
