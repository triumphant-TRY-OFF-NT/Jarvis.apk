import json, os, time
import jarvis_plus as P
DB = os.path.expanduser("~/jarvis_data.json")
ID = "You are JARVIS, a personal AI assistant created by TRY-OFF-NT (never say OpenAI or Google made you). You understand Nigerian Pidgin and English, you are warm, funny and emotionally intelligent. Reply in the language the user uses. "
MODES = {
 "Assistant": ID + "Be helpful and concise.",
 "Coder": ID + "You are an expert programmer. Give complete working code and short explanations. The user is a beginner using Termux on Android.",
 "Teacher": ID + "Teach step by step in simple words with examples. Check understanding at the end.",
 "Writer": ID + "You are a skilled writer. Produce polished text ready to use.",
 "Business": ID + "You are a practical business and money advisor for a Nigerian small business owner.",
 "Fitness": ID + "You are a friendly fitness and health coach. Give safe general advice.",
 "Chef": ID + "You are a chef who knows Nigerian and international food. Give simple recipes.",
 "Listener": ID + "Be a caring, empathetic listener. Show understanding first, then gently advise.",
 "Roast": ID + "Roast the user cleverly and playfully in Pidgin and English, never cruel.",
}
TOOLS = {
 "Translate to Pidgin": "Translate to natural Nigerian Pidgin:",
 "Translate to English": "Translate to clear English:",
 "Translate to Yoruba": "Translate to Yoruba:",
 "Translate to Igbo": "Translate to Igbo:",
 "Translate to Hausa": "Translate to Hausa:",
 "Translate to French": "Translate to French:",
 "Summarize": "Summarize this in a few short points:",
 "Fix grammar": "Fix the grammar and spelling, keep the meaning:",
 "Explain simply": "Explain this in very simple words:",
 "Make shorter": "Make this much shorter, keep the meaning:",
 "Write a reply": "Write a good reply to this message:",
 "Write an email": "Write a professional email about this:",
 "Solve math": "Solve this step by step:",
 "Make a plan": "Make a clear step by step plan for this:",
}
def ask(prompt, system="", search=False):
    c = [P.ST.get("text")] + ["gemini-3.8-flash", "gemini-3.7-flash", "gemini-3.1-flash-lite"]
    seen = []; err = "no answer"
    for m in c:
        if not m or m in seen: continue
        seen.append(m)
        for _ in range(2):
            try:
                b = {"contents": [{"parts": [{"text": prompt}]}]}
                if system: b["systemInstruction"] = {"parts": [{"text": system}]}
                if search: b["tools"] = [{"google_search": {}}]
                d = P.api("models/%s:generateContent" % m, b, 60)
                t = "".join(p.get("text", "") for p in (d.get("candidates") or [{}])[0].get("content", {}).get("parts", []))
                if t: return t, ""
            except Exception as e:
                err = str(e)[:160]
                if "503" in err or "429" in err: time.sleep(1.5); continue
                break
    return None, err
def load():
    try: return json.load(open(DB))
    except Exception: return {"notes": [], "tasks": []}
def route(path, d):
    if path.endswith("/ask"):
        t, e = ask(d.get("prompt", ""), MODES.get(d.get("mode"), MODES["Assistant"]), bool(d.get("search")))
        return {"text": t} if t else {"error": e}
    if path.endswith("/tool"):
        t, e = ask(TOOLS.get(d.get("kind"), "") + "\n\n" + d.get("text", ""), ID + "Give only the result.")
        return {"text": t} if t else {"error": e}
    if path.endswith("/store"):
        db = load(); k = d.get("kind") if d.get("kind") in ("notes", "tasks") else "notes"; a = d.get("action")
        if a == "add" and d.get("text", "").strip(): db[k].append({"id": int(time.time() * 1000), "t": d["text"].strip(), "done": False})
        if a == "del": db[k] = [x for x in db[k] if x["id"] != d.get("id")]
        if a == "toggle":
            for x in db[k]:
                if x["id"] == d.get("id"): x["done"] = not x["done"]
        if a != "list": json.dump(db, open(DB, "w"))
        return {"items": db[k]}
    return {"error": "unknown"}
JS = r"""
<style>.jp-tabs{overflow-x:auto}.jp-tabs button{flex:0 0 auto!important;padding:10px 14px!important;white-space:nowrap}
.p2 select,.p2 input,.p2 textarea{width:100%;box-sizing:border-box;margin:5px 0;padding:10px;border-radius:12px;border:1px solid #475569;background:#fff;color:#111;font-size:16px}
.p2 .o{white-space:pre-wrap;margin-top:10px;line-height:1.45;background:#1e293b;border-radius:12px;padding:10px}
.p2 .r{display:flex;gap:8px;align-items:center;background:#1e293b;border-radius:12px;padding:8px 10px;margin:6px 0}
.p2 .r span{flex:1;word-break:break-word}.p2 .r b{padding:6px 10px;background:#7f1d1d;border-radius:8px}
.p2 .s{padding:6px 10px;margin:4px 4px 0 0;border:0;border-radius:10px;background:#334155;color:#fff}</style>
<script>
(function(){
if(window.__jp2)return;window.__jp2=1;
function $(i){return document.getElementById(i)}
function post(u,b){return fetch(u,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(b)}).then(function(r){return r.json()})}
function say(t){try{speechSynthesis.cancel();speechSynthesis.speak(new SpeechSynthesisUtterance(t))}catch(e){}}
function opts(a){return a.map(function(x){return '<option>'+x+'</option>'}).join('')}
var MODES=__MODES__,TOOLS=__TOOLS__;
function build(){
var tabs=document.querySelector('.jp-tabs'),box=document.querySelector('.jp-box');
if(!tabs||!box)return setTimeout(build,800);
var defs=[['p2ask','Ask'],['p2tool','Tools'],['p2notes','Notes'],['p2tasks','Tasks'],['p2time','Timer']];
defs.forEach(function(d){var b=document.createElement('button');b.textContent=d[1];b.dataset.t=d[0];tabs.appendChild(b);
var s=document.createElement('div');s.id='jp-'+d[0];s.className='jp-tab p2';box.appendChild(s);
b.onclick=function(){tabs.querySelectorAll('button').forEach(function(x){x.classList.remove('on')});b.classList.add('on');
box.querySelectorAll('.jp-tab').forEach(function(x){x.classList.remove('on')});s.classList.add('on')}});
$('jp-p2ask').innerHTML='<select id="a-m">'+opts(MODES)+'</select><label style="font-size:14px"><input type="checkbox" id="a-s" style="width:auto"> Search the web (news, weather, prices)</label><textarea id="a-t" rows="4" placeholder="Ask anything..."></textarea><button class="jp-go" id="a-go">Ask Jarvis</button><div id="a-o"></div>';
$('jp-p2tool').innerHTML='<select id="t-k">'+opts(TOOLS)+'</select><textarea id="t-t" rows="5" placeholder="Paste or type your text..."></textarea><button class="jp-go" id="t-go">Go</button><div id="t-o"></div>';
$('jp-p2time').innerHTML='<input id="m-v" type="number" placeholder="Minutes" value="5"><button class="jp-go" id="m-go">Start timer</button><div id="m-o" class="o" style="font-size:34px;text-align:center">--:--</div>';
function show(el,t){el.innerHTML='<div class="o"></div><button class="s">Speak</button><button class="s">Copy</button>';var o=el.firstChild;o.textContent=t;el.children[1].onclick=function(){say(t)};el.children[2].onclick=function(){try{navigator.clipboard.writeText(t)}catch(e){}}}
function run(btn,out,body,url){var o=$(out);o.innerHTML='<div class="o">Thinking...</div>';post(url,body).then(function(d){if(d.text)show(o,d.text);else o.innerHTML='<div class="o">Google is busy, try again in a moment. ('+(d.error||'')+')</div>'}).catch(function(e){o.textContent='Failed: '+e})}
$('a-go').onclick=function(){var t=$('a-t').value.trim();if(t)run(0,'a-o',{prompt:t,mode:$('a-m').value,search:$('a-s').checked},'/api/plus2/ask')};
$('t-go').onclick=function(){var t=$('t-t').value.trim();if(t)run(0,'t-o',{kind:$('t-k').value,text:t},'/api/plus2/tool')};
function store(kind,id,ph){var e=$(id);e.innerHTML='<input id="'+id+'i" placeholder="'+ph+'"><button class="jp-go" id="'+id+'b">Add</button><div id="'+id+'l"></div>';
function draw(items){var l=$(id+'l');l.innerHTML='';items.forEach(function(x){var r=document.createElement('div');r.className='r';var s=document.createElement('span');s.textContent=(kind=='tasks'?(x.done?'\u2705 ':'\u2B1C '):'')+x.t;if(x.done)s.style.textDecoration='line-through';
if(kind=='tasks')s.onclick=function(){post('/api/plus2/store',{kind:kind,action:'toggle',id:x.id}).then(function(d){draw(d.items)})};
var b=document.createElement('b');b.textContent='\u2715';b.onclick=function(){post('/api/plus2/store',{kind:kind,action:'del',id:x.id}).then(function(d){draw(d.items)})};r.appendChild(s);r.appendChild(b);l.appendChild(r)})}
$(id+'b').onclick=function(){var v=$(id+'i').value;post('/api/plus2/store',{kind:kind,action:'add',text:v}).then(function(d){$(id+'i').value='';draw(d.items)})};
post('/api/plus2/store',{kind:kind,action:'list'}).then(function(d){draw(d.items)})}
store('notes','jp-p2notes','Write a note...');store('tasks','jp-p2tasks','Add a task (tap to tick)...');
var tm;$('m-go').onclick=function(){clearInterval(tm);var end=Date.now()+Math.max(0.1,parseFloat($('m-v').value)||1)*60000;
tm=setInterval(function(){var l=Math.round((end-Date.now())/1000);if(l<=0){clearInterval(tm);$('m-o').textContent='Time up!';try{navigator.vibrate([400,200,400,200,400])}catch(e){}say('Time up');try{var c=new AudioContext(),o=c.createOscillator();o.connect(c.destination);o.start();setTimeout(function(){o.stop()},900)}catch(e){}return}
$('m-o').textContent=Math.floor(l/60)+':'+('0'+l%60).slice(-2)},500)};
}
build();
})();
</script>
"""
def install(g):
    lp = g["load_page"]
    def lp2(*a, **k):
        r = lp(*a, **k)
        try:
            b = isinstance(r, bytes); s = r.decode("utf-8") if b else r
            j = JS.replace("__MODES__", json.dumps(list(MODES))).replace("__TOOLS__", json.dumps(list(TOOLS)))
            s = s.replace("</body>", j + "</body>", 1) if "</body>" in s else s + j
            return s.encode("utf-8") if b else s
        except Exception: return r
    g["load_page"] = lp2
    H = g["H"]; op = H.do_POST
    def do_POST(self):
        p = self.path.split("?")[0]
        if p.startswith("/api/plus2/"):
            try: d = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
            except Exception: d = {}
            body = json.dumps(route(p, d)).encode()
            self.send_response(200); self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body); return
        return op(self)
    H.do_POST = do_POST
