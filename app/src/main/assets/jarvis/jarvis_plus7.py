BLOCK = r"""
<style id="jv7-css">
#jp-orb{display:none!important}
#jp5-r3,#jp5-r4,#jp5-r5,#jp5-r6,#jp5-r7,#jp5-r8{display:none!important}
#jp5-c .s{white-space:nowrap;min-width:90px}
#jv7-chips{position:fixed;left:0;right:0;bottom:calc(84px + env(safe-area-inset-bottom,0px));z-index:50;display:flex;gap:8px;overflow-x:auto;padding:6px 12px;scrollbar-width:none}
#jv7-chips::-webkit-scrollbar{display:none}
.jv7-chip{flex:0 0 auto;padding:9px 14px;border-radius:18px;border:1px solid #ffffff2a;background:#1e293bee;color:#f1f5f9;font-size:14px;white-space:nowrap}
.jv7-live{width:46px!important;height:46px!important;min-width:0!important;padding:0!important;border-radius:50%!important;background:linear-gradient(135deg,#3b82f6,#7c3aed)!important;color:#fff!important;border:0!important;display:flex!important;align-items:center;justify-content:center;flex:none!important}
#jv-live-stop{display:none!important}
#jv-live-controls{left:10px!important;right:80px!important;gap:10px!important;justify-content:flex-start!important}
#jv-live-controls .jv-live-control:not(#jv-live-mic){width:54px!important;height:54px!important;font-size:0!important;position:relative;background:#ffffff1c!important;border:0!important;box-shadow:none!important}
#jv-live-controls .jv-live-control:not(#jv-live-mic):after{content:"";position:absolute;left:0;right:0;top:0;bottom:0;background-repeat:no-repeat;background-position:center;background-size:26px}
#jv-live-controls [data-jvk="cam"]{order:1}
#jv-live-controls [data-jvk="up"]{order:2}
#jv-live-controls [data-jvk="cam"]:after{background-image:url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='white' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'%3E%3Crect x='2' y='6' width='14' height='12' rx='3'/%3E%3Cpath d='M16 10l6-3v10l-6-3z'/%3E%3C/svg%3E")}
#jv-live-controls [data-jvk="up"]:after{background-image:url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='white' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'%3E%3Crect x='3' y='3' width='18' height='18' rx='4'/%3E%3Cpath d='M12 16V8M8.5 11.5L12 8l3.5 3.5'/%3E%3C/svg%3E")}
#jv-live-controls #jv-live-mic{order:3;width:120px!important;height:54px!important;border-radius:27px!important;font-size:0!important;position:relative;background:linear-gradient(180deg,#8ab4ff,#2f6fe0)!important;box-shadow:0 0 24px #4285f4aa!important}
#jv-live-controls #jv-live-mic:after{content:"";position:absolute;left:0;right:0;top:0;bottom:0;border-radius:27px;background:linear-gradient(#fff,#fff) calc(50% - 20px) 50%/5px 10px no-repeat,linear-gradient(#fff,#fff) calc(50% - 10px) 50%/5px 22px no-repeat,linear-gradient(#fff,#fff) 50% 50%/5px 30px no-repeat,linear-gradient(#fff,#fff) calc(50% + 10px) 50%/5px 20px no-repeat,linear-gradient(#fff,#fff) calc(50% + 20px) 50%/5px 10px no-repeat}
#jv-live-screen[data-state="listening"] #jv-live-mic:after,#jv-live-screen[data-state="speaking"] #jv-live-mic:after{animation:jv7bars .8s ease-in-out infinite}
#jv-live-controls #jv-live-mic.paused{background:#ffffff26!important;box-shadow:none!important}
#jv-live-controls #jv-live-mic.paused:after{opacity:.35;animation:none!important}
#jv7-x{position:absolute;right:12px;bottom:calc(24px + env(safe-area-inset-bottom,0px));width:54px;height:54px;border-radius:50%;border:0;background:#ffffff1c;color:#fff;font-size:24px;z-index:5}
@keyframes jv7bars{0%,100%{transform:scaleY(.55);opacity:.7}50%{transform:scaleY(1);opacity:1}}
</style>
<script>
(function(){
if(window.__jp7)return;window.__jp7=1;
var BAR="<svg viewBox='0 0 24 24' width='26' height='26' fill='none' stroke='currentColor' stroke-width='2.4' stroke-linecap='round'><path d='M4 10v4M8 6v12M12 3v18M16 7v10M20 10v4'/></svg>";
var MIC="<svg viewBox='0 0 24 24' width='24' height='24' fill='none' stroke='currentColor' stroke-width='1.8' stroke-linecap='round'><rect x='9' y='3' width='6' height='11' rx='3'/><path d='M5 11a7 7 0 0 0 14 0M12 18v3'/></svg>";
var ITEMS=[['\uD83C\uDFA8','Create image',0],['\uD83D\uDCAC','Ask',1],['\uD83C\uDF0D','Translate',2],['\u270D\uFE0F','Write',3],['\uD83D\uDCDD','Notes',4],['\u2705','Tasks',5],['\u23F1\uFE0F','Timer',6],['\uD83C\uDF89','Fun',7],['\u2139\uFE0F','What I can do',8]];
var ch=document.createElement('div');ch.id='jv7-chips';
ITEMS.forEach(function(it){var b=document.createElement('button');b.className='jv7-chip';b.textContent=it[0]+' '+it[2+0===2?1:1];b.textContent=it[0]+' '+it[1];b.onclick=function(){if(window.__jp5open)window.__jp5open(it[2])};ch.appendChild(b)});

function inLive(e){var s=document.getElementById('jv-live-screen');return s&&s.contains(e)}
function fix(){
var all=document.querySelectorAll('button,a,div,span');
for(var i=0;i<all.length;i++){var e=all[i];if(e.children.length!==0)continue;var t=e.textContent.replace(/\uFE0F/g,'').trim();
if(t.toLowerCase()==='live'&&!inLive(e)){var b=e.closest('button')||e;if(!b.classList.contains('jv7-live')){b.classList.add('jv7-live');b.innerHTML=BAR;b.setAttribute('aria-label','Live')}}
else if(t==='\uD83C\uDFA4'&&!inLive(e)){var m=e.closest('button')||e;m.innerHTML=MIC}}
var c=document.getElementById('jv-live-controls');
if(c){var k=0;c.querySelectorAll('.jv-live-control').forEach(function(b){if(b.id==='jv-live-mic')return;
if(!b.dataset.jvk){var s=(b.id+' '+(b.title||'')+' '+(b.getAttribute('aria-label')||'')).toLowerCase();
b.dataset.jvk=/cam/.test(s)?'cam':/gal|photo|upload|image/.test(s)?'up':(k==0?'cam':'up')}k++})}
var scr=document.getElementById('jv-live-screen');
if(scr&&!document.getElementById('jv7-x')){var x=document.createElement('button');x.id='jv7-x';x.textContent='\u2715';
x.onclick=function(){var s=document.getElementById('jv-live-stop');if(s)s.click()};scr.appendChild(x)}
if(!window.__jv7pad){var g=document.querySelectorAll('*');
for(var j=0;j<g.length;j++){var q=g[j];if(q.children.length===0&&q.textContent.indexOf('How can I help you')>-1){
for(var p=q.parentElement;p&&p!==document.body;p=p.parentElement){var o=getComputedStyle(p).overflowY;if(o==='auto'||o==='scroll'){window.__jv7pad=1;break}}
break}}}
}
setInterval(fix,1500);fix();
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
        except Exception:
            return r
    g["load_page"] = lp2
