JS = r"""
<script>
(function(){
if(window.__jp5)return;window.__jp5=1;
function $(i){return document.getElementById(i)}
function post(u,b){return fetch(u,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(b)}).then(function(r){return r.json()})}
function say(t){try{speechSynthesis.cancel();speechSynthesis.speak(new SpeechSynthesisUtterance(t))}catch(e){}}
function opts(a){return a.map(function(x){return '<option>'+x+'</option>'}).join('')}
var css='#jp5-page{display:none;position:fixed;top:0;left:0;right:0;bottom:0;z-index:100000;background:#0b1220;color:#f1f5f9;font-family:sans-serif;overflow:auto}'
+'#jp5-h{display:flex;align-items:center;gap:14px;padding:16px;font-size:20px;position:sticky;top:0;background:#0b1220;z-index:2}'
+'#jp5-b{font-size:30px;padding:0 10px}#jp5-c{padding:0 16px 60px}'
+'#jp5-c select,#jp5-c input,#jp5-c textarea{width:100%;box-sizing:border-box;margin:6px 0;padding:12px;border-radius:12px;border:1px solid #475569;background:#fff;color:#111;font-size:16px}'
+'#jp5-c .go{width:100%;margin-top:8px;padding:14px;border:0;border-radius:12px;background:#2563eb;color:#fff;font-size:16px}'
+'#jp5-c .o{white-space:pre-wrap;margin-top:12px;line-height:1.45;background:#1e293b;border-radius:12px;padding:12px}'
+'#jp5-c .r{display:flex;gap:8px;align-items:center;background:#1e293b;border-radius:12px;padding:10px;margin:6px 0}'
+'#jp5-c .r span{flex:1;word-break:break-word}#jp5-c .r b{padding:6px 10px;background:#7f1d1d;border-radius:8px}'
+'#jp5-c .s{padding:8px 12px;margin:6px 6px 0 0;border:0;border-radius:10px;background:#334155;color:#fff}'
+'#jp5-c .f{display:block;width:100%;margin:6px 0;padding:14px;border-radius:12px;border:0;background:#1e293b;color:#f1f5f9;font-size:16px;text-align:left}'
+'#jp5-c li{margin:7px 0;line-height:1.4}';
var st=document.createElement('style');st.textContent=css;document.head.appendChild(st);
var pg=document.createElement('div');pg.id='jp5-page';
pg.innerHTML='<div id="jp5-h"><span id="jp5-b">\u2190</span><b id="jp5-t"></b></div><div id="jp5-c"></div>';
document.body.appendChild(pg);
window.__jp5open=function(i){openPage(i)};$('jp5-b').onclick=function(){pg.style.display='none';try{speechSynthesis.cancel()}catch(e){}};
function show(el,t){el.innerHTML='<div class="o"></div><button class="s">Speak</button><button class="s">Copy</button>';
t=t.replace(/\*\*/g,'').replace(/^\s*\*\s+/gm,'\u2022 ').replace(/^#+\s*/gm,'');el.firstChild.textContent=t;el.children[1].onclick=function(){say(t)};el.children[2].onclick=function(){try{navigator.clipboard.writeText(t)}catch(e){}}}
function run(out,url,body){var o=$(out);o.innerHTML='<div class="o">Thinking...</div>';
post(url,body).then(function(d){if(d.text)show(o,d.text);else o.innerHTML='<div class="o">Google is busy, try again. ('+(d.error||'')+')</div>'}).catch(function(e){o.textContent='Failed: '+e})}
var MODES=['Assistant','Coder','Teacher','Writer','Business','Fitness','Chef','Listener','Roast'];
var LANGS=['Pidgin','English','Yoruba','Igbo','Hausa','French'];
var WTOOLS=['Summarize','Fix grammar','Explain simply','Make shorter','Write a reply','Write an email','Solve math','Make a plan'];
var FUN=[['\uD83D\uDD25 Roast me','Roast me properly, make am sweet'],['\uD83D\uDE02 Pidgin joke','Tell me a funny joke in Pidgin'],['\uD83D\uDCD6 Story time','Tell me a short interesting story'],['\uD83D\uDCAA Motivate me','Give me serious motivational advice'],['\uD83C\uDDF3\uD83C\uDDEC Pidgin lesson','Teach me 5 new Pidgin phrases'],['\uD83C\uDFAE Riddle','Give me a hard riddle, then wait for my answer']];
function store(c,kind,ph){c.innerHTML='<input id="si" placeholder="'+ph+'"><button class="go" id="sb">Add</button><div id="sl"></div>';
function draw(items){var l=$('sl');l.innerHTML='';items.forEach(function(x){var r=document.createElement('div');r.className='r';var s=document.createElement('span');
s.textContent=(kind=='tasks'?(x.done?'\u2705 ':'\u2B1C '):'')+x.t;if(x.done)s.style.textDecoration='line-through';
if(kind=='tasks')s.onclick=function(){post('/api/plus2/store',{kind:kind,action:'toggle',id:x.id}).then(function(d){draw(d.items)})};
var b=document.createElement('b');b.textContent='\u2715';b.onclick=function(){post('/api/plus2/store',{kind:kind,action:'del',id:x.id}).then(function(d){draw(d.items)})};
r.appendChild(s);r.appendChild(b);l.appendChild(r)})}
$('sb').onclick=function(){post('/api/plus2/store',{kind:kind,action:'add',text:$('si').value}).then(function(d){$('si').value='';draw(d.items)})};
post('/api/plus2/store',{kind:kind,action:'list'}).then(function(d){draw(d.items)})}
var PAGES=[
['\uD83C\uDFA8','Create images',function(c){
c.innerHTML='<textarea id="ip" rows="3" placeholder="Describe the picture..."></textarea><button class="go" id="ig">Create picture</button><div id="io"></div>';
$('ig').onclick=function(){var p=$('ip').value.trim();if(!p)return;var o=$('io');o.textContent='Creating... please wait';
post('/api/plus/image',{prompt:p}).then(function(d){
if(d.data){o.innerHTML='';var im=new Image();im.src='data:'+d.mime+';base64,'+d.data;im.style.cssText='width:100%;border-radius:14px';o.appendChild(im);return}
o.innerHTML='<div class="o">Gemini image quota is used up, using the free backup maker...</div>';
var im2=new Image();im2.style.cssText='width:100%;border-radius:14px;margin-top:10px';
im2.onload=function(){o.firstChild.textContent='Done. Press and hold the picture to save it.'};
im2.onerror=function(){o.innerHTML='<div class="o">Could not create the picture. Check your internet and try again.</div>'};
im2.src='https://image.pollinations.ai/prompt/'+encodeURIComponent(p)+'?width=768&height=768&nologo=true';o.appendChild(im2)
}).catch(function(e){o.textContent='Failed: '+e})}}],
['\uD83D\uDCAC','Ask Jarvis',function(c){
c.innerHTML='<select id="am">'+opts(MODES)+'</select><label><input type="checkbox" id="as" style="width:auto"> Search the web (news, weather, prices)</label><textarea id="at" rows="4" placeholder="Ask anything..."></textarea><button class="go" id="ag">Ask</button><div id="ao"></div>';
$('ag').onclick=function(){var t=$('at').value.trim();if(t)run('ao','/api/plus2/ask',{prompt:t,mode:$('am').value,search:$('as').checked})}}],
['\uD83C\uDF0D','Translate',function(c){
c.innerHTML='<select id="tl">'+opts(LANGS)+'</select><textarea id="tt" rows="5" placeholder="Type or paste text..."></textarea><button class="go" id="tg">Translate</button><div id="to"></div>';
$('tg').onclick=function(){var t=$('tt').value.trim();if(t)run('to','/api/plus2/tool',{kind:'Translate to '+$('tl').value,text:t})}}],
['\u270D\uFE0F','Writing tools',function(c){
c.innerHTML='<select id="wk">'+opts(WTOOLS)+'</select><textarea id="wt" rows="5" placeholder="Paste or type your text..."></textarea><button class="go" id="wg">Go</button><div id="wo"></div>';
$('wg').onclick=function(){var t=$('wt').value.trim();if(t)run('wo','/api/plus2/tool',{kind:$('wk').value,text:t})}}],
['\uD83D\uDCDD','Notes',function(c){store(c,'notes','Write a note...')}],
['\u2705','Tasks',function(c){store(c,'tasks','Add a task (tap to tick)...')}],
['\u23F1\uFE0F','Timer',function(c){
c.innerHTML='<input id="mv" type="number" value="5" placeholder="Minutes"><button class="go" id="mg">Start timer</button><div class="o" id="mo" style="font-size:40px;text-align:center">--:--</div>';
var tm;$('mg').onclick=function(){clearInterval(tm);var end=Date.now()+Math.max(0.1,parseFloat($('mv').value)||1)*60000;
tm=setInterval(function(){var l=Math.round((end-Date.now())/1000);if(l<=0){clearInterval(tm);$('mo').textContent='Time up!';try{navigator.vibrate([400,200,400,200,400])}catch(e){}say('Time up');return}
$('mo').textContent=Math.floor(l/60)+':'+('0'+l%60).slice(-2)},500)}}],
['\uD83C\uDF89','Fun',function(c){
c.innerHTML='<div id="fb"></div><div id="fo"></div>';
FUN.forEach(function(f){var b=document.createElement('button');b.className='f';b.textContent=f[0];b.onclick=function(){run('fo','/api/plus2/ask',{prompt:f[1],mode:'Assistant',search:false})};$('fb').appendChild(b)})}],
['\u2139\uFE0F','What Jarvis can do',function(c){
c.innerHTML='<b>Can</b><ul><li>Chat in English and Pidgin, jokes, roasts, advice</li><li>Look at photos you send and explain them</li><li>Create pictures (quota or backup maker)</li><li>Translate, summarize, fix grammar, write emails</li><li>Notes, tasks and a timer</li><li>Live voice talking</li></ul><b>Cannot (yet)</b><ul><li>Float over other apps (needs a native Android app)</li><li>See your screen without your permission</li><li>Make videos or music</li></ul>'}]
];
function openPage(i){$('jp5-t').textContent=PAGES[i][0]+' '+PAGES[i][1];var c=$('jp5-c');c.innerHTML='';pg.style.display='block';PAGES[i][2](c)}
setInterval(function(){
var old=$('jp-side');if(old)old.style.display='none';
if($('jp5-r0'))return;
var all=document.querySelectorAll('*');
for(var i=0;i<all.length;i++){var e=all[i];
if(e.children.length===0&&e.textContent.trim()==='Customize'){
var row=e.parentElement;if(!row||!row.parentNode)continue;var prev=row;
PAGES.forEach(function(p,n){var c=row.cloneNode(true);c.id='jp5-r'+n;
var l=c.querySelectorAll('*');for(var j=0;j<l.length;j++){if(l[j].children.length===0&&l[j].textContent.trim()==='Customize')l[j].textContent=p[0]+'  '+p[1]}
c.onclick=function(ev){ev.stopPropagation();openPage(n)};
row.parentNode.insertBefore(c,prev.nextSibling);prev=c});
break}}},1500);
})();
</script>
"""
def install(g):
    try:
        import jarvis_plus3 as P3
        if not P3.STICK[0]:
            P3.STICK[0] = "gemini-3.1-flash-lite"
    except Exception as e:
        print("stick skipped:", e)
    lp = g["load_page"]
    def lp2(*a, **k):
        r = lp(*a, **k)
        try:
            b = isinstance(r, bytes); s = r.decode("utf-8") if b else r
            s = s.replace("</body>", JS + "</body>", 1) if "</body>" in s else s + JS
            return s.encode("utf-8") if b else s
        except Exception:
            return r
    g["load_page"] = lp2
