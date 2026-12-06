BLOCK = r"""
<style id="jv9-css">
#jv-live-orb{display:none!important}
#jv9-globe{display:block;flex:none;pointer-events:none}
</style>
<script>
(function(){
if(window.__jp9)return;window.__jp9=1;
var cv=null,ctx=null,pts=[],dust=[],t=0,ay=0,N=230,i,d;
for(i=0;i<N;i++){var y=1-(i/(N-1))*2,r=Math.sqrt(1-y*y),th=i*2.399963;pts.push([Math.cos(th)*r,y,Math.sin(th)*r])}
for(d=0;d<120;d++){var a=Math.random()*6.283,b=Math.acos(2*Math.random()-1),rr=1.12+Math.random()*0.5;dust.push([rr*Math.sin(b)*Math.cos(a),rr*Math.cos(b),rr*Math.sin(b)*Math.sin(a),Math.random()*6.283])}
function rot(p,yy,ax){var x=p[0]*Math.cos(yy)+p[2]*Math.sin(yy),z=-p[0]*Math.sin(yy)+p[2]*Math.cos(yy),y=p[1];
return [x,y*Math.cos(ax)-z*Math.sin(ax),y*Math.sin(ax)+z*Math.cos(ax)]}
function mount(){
var stage=document.getElementById('jv-live-stage');if(!stage)return;
var size=Math.round(Math.min(window.innerWidth*0.94,window.innerHeight*0.52));
if(!cv||!cv.isConnected){cv=document.createElement('canvas');cv.id='jv9-globe';stage.appendChild(cv);ctx=cv.getContext('2d')}
var dpr=Math.min(window.devicePixelRatio||1,2);
if(cv.dataset.s!==String(size)){cv.dataset.s=String(size);cv.style.width=size+'px';cv.style.height=size+'px';cv.width=Math.round(size*dpr);cv.height=Math.round(size*dpr)}
}
function draw(){
requestAnimationFrame(draw);
var scr=document.getElementById('jv-live-screen');
if(!scr||!scr.classList.contains('open')||!cv||!ctx)return;
var st=scr.getAttribute('data-state')||'listening';
ay+=st==='thinking'?0.022:st==='speaking'?0.012:0.005;t+=0.016;
var pul=st==='speaking'?1+0.05*Math.sin(t*10)+0.03*Math.sin(t*6.3):st==='listening'?1+0.025*Math.sin(t*2.2):1+0.02*Math.sin(t*4);
var col=st==='thinking'?'150,130,255':st==='speaking'?'110,220,255':'56,189,248';
var W=cv.width,cx=W/2,cy=W/2,R=W*0.30*pul,u,m,p,q,k;
ctx.clearRect(0,0,W,W);
var g=ctx.createRadialGradient(cx,cy,0,cx,cy,R*1.5);
g.addColorStop(0,'rgba('+col+',0.55)');g.addColorStop(0.35,'rgba('+col+',0.16)');g.addColorStop(1,'rgba('+col+',0)');
ctx.fillStyle=g;ctx.fillRect(0,0,W,W);
ctx.lineWidth=Math.max(1,W/420);ctx.strokeStyle='rgba('+col+',0.38)';
for(m=0;m<6;m++){var L=m*Math.PI/6;ctx.beginPath();
for(u=0;u<=48;u++){var ang=u/48*6.2832;p=rot([Math.sin(ang)*Math.cos(L),Math.cos(ang),Math.sin(ang)*Math.sin(L)],ay,0.35);
var sx=cx+p[0]*R*(1+p[2]*0.08),sy=cy-p[1]*R*(1+p[2]*0.08);u?ctx.lineTo(sx,sy):ctx.moveTo(sx,sy)}ctx.stroke()}
var lats=[-0.7,-0.35,0,0.35,0.7];
for(k=0;k<lats.length;k++){var yy=lats[k],rd=Math.sqrt(1-yy*yy);ctx.beginPath();
for(u=0;u<=48;u++){var an=u/48*6.2832;p=rot([Math.cos(an)*rd,yy,Math.sin(an)*rd],ay,0.35);
var tx=cx+p[0]*R*(1+p[2]*0.08),ty=cy-p[1]*R*(1+p[2]*0.08);u?ctx.lineTo(tx,ty):ctx.moveTo(tx,ty)}ctx.stroke()}
for(k=0;k<pts.length;k++){p=rot(pts[k],ay,0.35);var dep=(p[2]+1)/2,s=W/150*(0.6+0.8*dep);
ctx.fillStyle='rgba(190,235,255,'+(0.2+0.65*dep)+')';ctx.fillRect(cx+p[0]*R*(1+p[2]*0.08)-s/2,cy-p[1]*R*(1+p[2]*0.08)-s/2,s,s)}
for(k=0;k<dust.length;k++){q=rot(dust[k],ay*0.5,0.2);var tw=0.15+0.35*Math.abs(Math.sin(t*1.6+dust[k][3])),s2=W/210;
ctx.fillStyle='rgba(150,220,255,'+tw+')';ctx.fillRect(cx+q[0]*R-s2/2,cy-q[1]*R-s2/2,s2,s2)}
var cg=ctx.createRadialGradient(cx,cy,0,cx,cy,R*0.3);cg.addColorStop(0,'rgba(255,255,255,0.9)');cg.addColorStop(0.3,'rgba('+col+',0.6)');cg.addColorStop(1,'rgba('+col+',0)');
ctx.fillStyle=cg;ctx.fillRect(cx-R*0.3,cy-R*0.3,R*0.6,R*0.6);
ctx.font='700 '+Math.round(W*0.06)+'px sans-serif';ctx.textAlign='center';ctx.textBaseline='middle';
if('letterSpacing' in ctx)ctx.letterSpacing=Math.round(W*0.014)+'px';
ctx.fillStyle='rgba(255,255,255,0.93)';ctx.fillText('TRY-OFF-NT',cx,cy+R*0.12);
if('letterSpacing' in ctx)ctx.letterSpacing='0px';
}
setInterval(mount,1000);mount();requestAnimationFrame(draw);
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
