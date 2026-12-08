/* All coordinates describe the same quarter-view stage, with actors anchored at their feet. */
window.giantModules = Object.create(null);
window.G = (() => {
  const palettes = {
    jurassic: ['#b8c7a3','#90ac8d','#708f76','#567968','#43695f','#677e5a','#404e43','#d9d2ae'],
    primitive: ['#ddc5a0','#c4ad82','#a89268','#927f58','#776948','#87744b','#524e40','#e6d4ab'],
    medieval: ['#c0c4b4','#a5ad9c','#919c8e','#7d897d','#6a776e','#737e68','#4d5854','#d6d5c0'],
    future: ['#b4ccce','#93b0b7','#7c9ba5','#69858e','#55727d','#648687','#485c66','#d5e1d9'],
    alien: ['#c8c1d6','#a9a2bf','#978bab','#857699','#736789','#7c7799','#524862','#dad1df']
  };
  function poly(c,p,fill,stroke) {
    c.beginPath(); c.moveTo(...p[0]); for(const q of p.slice(1))c.lineTo(...q); c.closePath();
    c.fillStyle=fill; c.fill(); if(stroke){c.strokeStyle=stroke;c.lineWidth=1;c.stroke()}
  }
  function line(c,x,y,xx,yy,col,w=1){c.strokeStyle=col;c.lineWidth=w;c.beginPath();c.moveTo(x,y);c.lineTo(xx,yy);c.stroke()}
  function ellipse(c,x,y,rx,ry,fill){c.beginPath();c.ellipse(x,y,rx,ry,0,0,2*Math.PI);c.fillStyle=fill;c.fill()}
  function shadow(c,x,y,rx,ry){ellipse(c,x+rx*.12,y+1,rx,ry,'rgba(26,42,38,.20)')}
  function tone(col,d) {
    if(!/^#[a-f\d]{6}$/i.test(col))return col;
    const n=parseInt(col.slice(1),16);
    return 'rgb('+[n>>16,(n>>8)&255,n&255].map(v=>Math.max(0,Math.min(255,Math.round(v+d)))).join(',')+')'
  }
  function rng(seed){let z=2166136261; for(const v of String(seed))z=Math.imul(z^v.charCodeAt(0),16777619);return ()=>((z=Math.imul(z,1664525)+1013904223|0)>>>0)/4294967296}
  function stone(c,x,y,s,colors){
    c.save();c.translate(x,y);c.scale(s,s);shadow(c,0,0,34,9);
    poly(c,[[-33,-8],[-24,-32],[-3,-44],[19,-38],[31,-19],[26,-4],[3,3],[-20,1]],colors[1]);
    poly(c,[[-24,-32],[-3,-44],[19,-38],[7,-24],[-12,-19]],colors[0]);
    poly(c,[[7,-24],[19,-38],[31,-19],[26,-4],[3,3]],colors[2]);
    poly(c,[[-33,-8],[-24,-32],[-12,-19],[-20,1]],colors[3]);
    line(c,-2,-34,7,-31,colors[1]);line(c,10,-19,17,-23,colors[1]);c.restore();
  }
  function rock(c,x,y,s=1){stone(c,x,y,s,['#e4d9b9','#adad94','#7a897e','#8d9b89'])}
  function tree(c,x,y,s,p){
    shadow(c,x,y,11*s,3*s);
    poly(c,[[x-1.5*s,y],[x+2*s,y],[x+1.2*s,y-22*s],[x-1*s,y-24*s]],p[6]);
    for(let i=0;i<3;i++){
      const yc=y-(i*6+5)*s,r=(10-i*2.2)*s;
      poly(c,[[x,yc-(17-i*2)*s],[x-r,yc],[x,yc+2*s],[x+r*.9,yc]],p[i%2?4:5]);
      poly(c,[[x,yc-(17-i*2)*s],[x,yc+2*s],[x+r*.9,yc]],p[4]);
    }
  }
  const cached = new Map();
  function world(c,theme='jurassic',seed=1){
    const key=theme+':'+seed;
    if(!cached.has(key)){
      const layer=document.createElement('canvas');layer.width=960;layer.height=540;
      const a=layer.getContext('2d'),p=palettes[theme]||palettes.jurassic,R=rng(key);
      const gradient=a.createLinearGradient(130,0,860,570);gradient.addColorStop(0,p[0]);gradient.addColorStop(.7,p[1]);gradient.addColorStop(1,p[2]);a.fillStyle=gradient;a.fillRect(0,0,960,540);
      // Tile silhouettes create a ground plane without an orthographic horizon.
      for(let y=-65;y<600;y+=32)for(let x=-80;x<1080;x+=128){
        const xx=x+(Math.round((y+65)/32)%2)*64;
        a.globalAlpha=.035+R()*.055;poly(a,[[xx,y],[xx+64,y+32],[xx,y+64],[xx-64,y+32]],R()>.5?'#ffffff':'#334c44');
      }
      a.globalAlpha=1;
      for(let i=0;i<3;i++){
        const x=-60+i*28,y=94-i*20;
        poly(a,[[x,-5],[x+370-i*36,-5],[x+310,y-37],[x+200,y+14],[x+130,y+15],[x+62,y+50],[x,y+53]],p[2+i%2]);
        poly(a,[[x,y+53],[x+62,y+50],[x+130,y+15],[x+200,y+14],[x+310,y-37],[x+310,y-26],[x+207,y+28],[x+133,y+29],[x+68,y+63],[x,y+68]],p[3+i%2]);
      }
      const paths=[[[780,-15],[746,19],[694,40],[662,68],[600,84]],[[980,410],[902,437],[871,467],[771,496],[688,549]]];
      for(const path of paths){a.beginPath();a.moveTo(...path[0]);for(const q of path.slice(1))a.lineTo(...q);a.lineWidth=3;a.strokeStyle=p[2];a.stroke()}
      for(let i=0;i<1500;i++){
        const x=R()*960,y=R()*540;a.globalAlpha=.14+R()*.13;
        line(a,x,y,x+R()*3.5+.4,y+R()*1.3,R()>.55?p[4]:p[7],.7);
      }
      a.globalAlpha=1;
      for(let i=0;i<53;i++){
        const side=i%3,x=side===0?R()*170:side===1?800+R()*160:R()*960,y=side===2?R()*54:54+R()*450;
        if((theme==='jurassic'||theme==='primitive'||theme==='medieval')&&i%3!==0)tree(a,x,y,.38+R()*.65,p);
        else if(theme==='alien'&&i%3!==0){
          const h=7+R()*20;
          poly(a,[[x,y],[x-5,y-7],[x+1,y-h],[x+6,y-8]],p[3]);poly(a,[[x,y],[x+1,y-h],[x+6,y-8]],p[5]);
        } else stone(a,x,y,.08+R()*.22,[p[7],p[2],p[3],p[4]]);
      }
      // Limit cached terrain memory when browsing the contact sheets.
      if(cached.size>=9)cached.delete(cached.keys().next().value);
      cached.set(key,layer);
    }
    c.drawImage(cached.get(key),0,0);
  }
  function limb(c,a,b,d,w,col,dark){
    const seg=(a,b,w1,w2)=>{
      let dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy)||1,nx=-dy/len,ny=dx/len;
      const pt=(p,r)=>[p[0]+nx*r,p[1]+ny*r];
      poly(c,[pt(a,w1),pt(a,-w1),pt(b,-w2),pt(b,w2)],col);
      poly(c,[pt(a,-w1),pt(b,-w2),pt(b,-w2*.30),pt(a,-w1*.1)],dark);
    };
    seg(a,b,w,w*.8);seg(b,d,w*.86,w*.62);
  }
  function giant(c,x,y,s=1,o={}){
    const pose=o.pose||'stand', base=o.color||'#ac6346', hi=tone(base,32), mid=tone(base,8),lo=tone(base,-30),deep=tone(base,-53),cloth='#e4d3aa',ink='#343d3b';
    const up=Math.min(1.65,Math.max(.65,o.upper||1)),lw=Math.min(1.65,Math.max(.65,o.lower||1));
    shadow(c,x,y,s*(pose==='down'?49:26),s*(pose==='down'?10:7));
    c.save();c.translate(x,y);c.scale(s*(o.flip?-1:1),s);
    if(pose==='down'){c.translate(-35,-7);c.rotate(1.44)}
    if(pose==='fall'){c.translate(0,-4);c.rotate(.69)}
    let hip=[0,-44],nearFoot=[-12,-4],farFoot=[17,-7],nearK=[-13,-24],farK=[15,-25];
    if(pose==='dash'){hip=[-2,-38];nearFoot=[-34,-6];farFoot=[29,-9];nearK=[-14,-16];farK=[31,-28]}
    if(pose==='kneel'){hip=[-4,-24];nearK=[-25,-4];nearFoot=[-38,-3];farK=[20,-24];farFoot=[21,-4]}
    if(pose==='brace'||pose==='strike'){nearFoot=[-23,-4];farFoot=[24,-6];nearK=[-21,-22]}
    const boots=o.armor==='lower'?'#394d56':'#473e35',greave=o.armor==='lower'?'#9ab3b0':cloth;
    for(const [k,f,back] of [[farK,farFoot,true],[nearK,nearFoot,false]]){
      limb(c,[hip[0]+(back?7:-6),hip[1]],k,f,(back?6:7)*lw,back?lo:mid,deep);
      poly(c,[[f[0]-5*lw,f[1]],[f[0]-5*lw,f[1]-13],[f[0]+5*lw,f[1]-14],[f[0]+4*lw,f[1]-2]],back?ink:greave);
      poly(c,[[f[0]-6*lw,f[1]-5],[f[0]+4*lw,f[1]-6],[f[0]+12*lw,f[1]-2],[f[0]+11*lw,f[1]+2],[f[0]-6*lw,f[1]+2]],boots);
    }
    c.translate(...hip);c.rotate((o.lean||0)*.42+(pose==='dash'?.34:pose==='strike'?.18:pose==='kneel'?.14:0));
    const shoulder=[-16*up,-38],front=[16*up,-39];
    const lifted=pose==='lift',striking=pose==='strike',dashing=pose==='dash';
    limb(c,front,lifted?[27,-53]:striking?[32,-37]:[25,-20],lifted?[18,-74]:striking?[54,-39]:[25,-5],8,lo,deep);
    poly(c,[[-10,-1],[-15*up,-20],[-21*up,-39],[-12*up,-46],[9*up,-46],[20*up,-40],[17*up,-24],[9,-7],[9,1]],mid);
    poly(c,[[-19*up,-36],[-13*up,-44],[2,-43],[8,-32],[-1,-26],[-12,-29]],hi);
    poly(c,[[8,-32],[5,-42],[17*up,-40],[17*up,-33],[11,-28]],hi);
    poly(c,[[-12,-29],[-1,-24],[1,-5],[-8,-6]],lo);
    poly(c,[[-13,-8],[9,-9],[14,-2],[12,7],[0,12],[-16,6]],cloth);
    poly(c,[[-15,-8],[11,-10],[13,-6],[-14,-2]],'#833d30');
    poly(c,[[0,-4],[7,-5],[8,9],[2,16],[-1,11]],'#a74f35');
    if(o.armor==='upper'){
      poly(c,[[-23*up,-34],[-22*up,-43],[-12*up,-51],[2,-47],[9,-37],[-5,-31]],'#486268');
      poly(c,[[-22*up,-43],[-12*up,-51],[2,-47],[-9,-42]],'#adbbb0');
    }
    c.save();c.translate(2,-45);
    poly(c,[[-7,-13],[-6,-20],[3,-23],[10,-19],[12,-12],[15,-8],[11,-7],[10,0],[3,3],[-6,-1]],hi);
    poly(c,[[-9,-17],[-6,-23],[3,-25],[10,-22],[12,-17],[5,-18],[1,-13],[-3,-13],[-4,-4],[-9,-5],[-12,-13]],ink);
    poly(c,[[6,-5],[10,-6],[10,0],[4,4],[-2,1],[-5,-5],[0,-1]],deep);
    line(c,7,-13,11,-13,ink,1.3);line(c,-6,-7,-4,-6,'#f3cc79',2);c.restore();
    const elbow=lifted?[-28,-58]:striking?[-19,-24]:dashing?[-29,-26]:[-23*up,-20],hand=lifted?[-16,-75]:striking?[-5,-20]:dashing?[-38,-34]:[-20*up,-6];
    limb(c,shoulder,elbow,hand,8.3,mid,lo);
    const a=[elbow[0]*.36+hand[0]*.64,elbow[1]*.36+hand[1]*.64];
    limb(c,elbow,a,hand,5.9,cloth,'#ac9b7b');
    ellipse(c,hand[0],hand[1],5.1,5.4,mid);
    c.restore();
  }
  function dino(c,x,y,s=1,o={}){
    const base=o.color||'#637b57',lit=tone(base,33),low=tone(base,-23),deep=tone(base,-46),belly='#c7c49b';
    shadow(c,x,y,48*s,10*s);c.save();c.translate(x,y);c.scale(s*(o.flip?-1:1),s);
    if(o.pose==='down'){c.translate(0,0);c.scale(1,.49);c.rotate(-.13)}
    const run=o.pose==='dash';
    limb(c,[2,-40],[15,-20],run?[26,-7]:[12,-3],6,low,deep);
    poly(c,[[-3,-44],[-32,-43],[-55,-38],[-73,-44],[-57,-33],[-30,-31],[-9,-27]],base);
    poly(c,[[-27,-31],[-55,-35],[-73,-44],[-55,-32],[-24,-27],[-8,-26]],low);
    poly(c,[[-29,-39],[-21,-53],[-3,-60],[17,-58],[28,-49],[42,-61],[45,-72],[61,-78],[77,-72],[85,-62],[83,-56],[68,-55],[63,-48],[52,-46],[32,-33],[18,-22],[-7,-20],[-27,-28]],base);
    poly(c,[[-21,-53],[-3,-60],[17,-58],[24,-52],[6,-51],[-9,-43],[-25,-39]],lit);
    poly(c,[[4,-23],[17,-29],[35,-36],[51,-50],[66,-54],[64,-48],[51,-45],[32,-31],[18,-22],[-6,-20]],belly);
    poly(c,[[44,-71],[60,-77],[75,-71],[67,-67],[51,-62]],lit);
    for(let i=0;i<6;i++){let xx=-30+i*8,yy=-46-Math.sin(i/6*Math.PI)*13;poly(c,[[xx,yy],[xx+2,yy-5],[xx+6,yy]],belly)}
    limb(c,[-12,-38],[-19,-23],run?[-31,-9]:[-15,-5],8.8,base,low);
    const fx=run?-31:-15,fy=run?-9:-5;poly(c,[[fx-5,fy-3],[fx+4,fy-4],[fx+11,fy],[fx+15,fy+3],[fx-7,fy+3]],deep);
    limb(c,[30,-40],[36,-35],[41,-37],2.6,low,deep);
    line(c,69,-59,82,-60,deep,1.5);ellipse(c,64,-67,2.1,1.8,'#f8da89');ellipse(c,64.5,-67,.8,1.1,deep);
    c.restore()
  }
  function ring(c,x,y,rx,ry,angle=0,intensity=0){
    c.save();c.lineWidth=2;c.strokeStyle='rgba(238,249,228,.78)';c.beginPath();c.ellipse(x,y,rx,ry,0,0,2*Math.PI);c.stroke();
    if(intensity>0){
      const spread=.72+intensity*.63;
      for(let i=0;i<64;i++){
        const t=i/64,th=angle-spread+t*2*spread,op=Math.sin(Math.PI*t)*Math.min(1,intensity);
        c.beginPath();c.ellipse(x,y,rx,ry,0,th,th+spread/31);c.lineWidth=3+6*op;c.strokeStyle='rgba(224,78,39,'+(.16+.8*op)+')';c.stroke()
      }
      const ax=x+Math.cos(angle)*rx,ay=y+Math.sin(angle)*ry;
      c.translate(ax,ay);c.rotate(Math.atan2(Math.sin(angle)*ry,Math.cos(angle)*rx));poly(c,[[9,0],[-4,-4],[-4,4]],'#fff0c8');
    }c.restore()
  }
  function arrow(c,x,y,xx,yy,color='#fbefc5'){
    c.save();const rad=Math.atan2(yy-y,xx-x);line(c,x,y,xx,yy,'rgba(32,40,35,.45)',5);line(c,x,y,xx,yy,color,3);c.translate(xx,yy);c.rotate(rad);
    poly(c,[[3,0],[-10,-6],[-8,0],[-10,6]],color);c.restore()
  }
  function tag(c,x,y,str){c.save();c.font='600 15px "Malgun Gothic",sans-serif';const w=c.measureText(str).width+22;
    const xx=Math.max(w/2+4,Math.min(956-w/2,x));c.fillStyle='rgba(30,43,38,.90)';c.beginPath();c.roundRect(xx-w/2,y-13,w,26,5);c.fill();c.fillStyle='#fff5df';c.textAlign='center';c.textBaseline='middle';c.fillText(str,xx,y+.5);c.restore()}
  return {world,giant,dino,rock,ring,arrow,tag,shadow};
})();
