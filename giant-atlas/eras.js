/* Era environments. Each frame is a still composition in the common 960 × 540 viewport. */
(() => {
  "use strict";

  const scenes = [
    { id: "era-basalt", title: "쥐라기 · 현무암 협곡", summary: "길목을 차지한 공룡과 바위가 한 장면에 있다. 숲길이 갈라지는 협곡은 시대 배경 제안이다.", watch: "거인이 들어 올린 바위와 뒤로 밀린 공룡의 위치를 비교해 봐.", steps: ["좁은 길목", "바위를 들다", "길이 열리다"] },
    { id: "era-nest", title: "쥐라기 · 둥지 평원", summary: "둥지와 알은 그대로 두고 거인의 크기를 바꿨다. 소형 공룡 무리를 만나는 장면을 상상한 시안이다.", watch: "알의 크기를 기준으로 거인의 발자국과 공룡의 상대 크기를 봐.", steps: ["둥지에 접근", "무리가 흩어짐", "발아래의 무리"] },
    { id: "era-camp", title: "원시 · 강가의 취락", summary: "강변의 움막, 말리는 가죽, 불씨로 원시 취락을 표현했다. 같은 움막을 세 성장 시점에 다시 본다.", watch: "같은 지붕이 처음에는 눈높이에 있고 마지막에는 무릎 아래로 내려가.", steps: ["움막 사이", "지붕 너머", "취락을 내려다봄"] },
    { id: "era-palisade", title: "원시 · 통나무 울타리", summary: "물체끼리 부딪혀 반응이 이어지는 규칙을 목책에 적용한 제안이다. 쓰러진 통나무가 새 발판이 된다.", watch: "첫 기둥이 넘어간 방향과 다음 기둥이 눕는 순서를 봐.", steps: ["목책에 접근", "첫 기둥이 기욺", "옆으로 번진 충돌"] },
    { id: "era-gate", title: "중세 · 성문 돌파", summary: "두 탑과 중앙 성문이 길을 막는다. 공격할 때와 몸이 커진 뒤 성문을 넘어설 때의 차이를 그렸다.", watch: "충돌 전후에 남은 문설주와 바닥에 흩어진 돌이 길의 폭을 보여 줘.", steps: ["닫힌 성문", "문짝이 밀림", "무너진 입구"] },
    { id: "era-market", title: "중세 · 시장 골목", summary: "시장에 들어선 거인의 동선을 따라 작은 건물이 차례로 무너진다. 골목 배치와 파괴 범위는 연출 제안이다.", watch: "발이 지난 줄의 건물과 건너편에 남은 건물을 비교해 봐.", steps: ["시장에 진입", "첫 지붕 붕괴", "골목을 가로지름"] },
    { id: "era-transit", title: "미래 · 도심 고가선", summary: "미래 도시의 크기를 열차와 교각으로 읽는 장면이다. 거인이 같은 고가선 아래에서 선로 높이까지 성장한다.", watch: "세 컷에서 교각과 열차는 같은 크기야. 거인의 어깨가 어디까지 올라오는지 봐.", steps: ["교각 아래", "차량과 눈높이", "선로를 넘는 키"] },
    { id: "era-walker", title: "미래 · 중장 보행기", summary: "미래의 적 후보로 넓은 지지대를 가진 보행기를 상상했다. 한쪽 다리를 드는 순간 균형이 바뀌는 장면이다.", watch: "지면에 닿아 있는 발과 들린 발, 몸통이 쏠린 방향을 차례로 봐.", steps: ["양발로 지탱", "한 발을 듦", "몸통이 기욺"] },
    { id: "era-crystal", title: "외계 · 결정 숲", summary: "바위 들기와 투척을 외계 지형에 옮긴 시안이다. 한 줄로 자란 결정 사이로 큰 조각이 날아간다.", watch: "중앙의 밝은 결정 조각을 따라가면 첫 충돌이 어디서 일어나는지 보여.", steps: ["결정 사이의 길", "조각을 던짐", "결정의 연쇄 반응"] },
    { id: "era-orbit", title: "외계 · 환형 유적", summary: "마지막 시대의 후보 장면. 거대한 환형 유적 앞에서 보스가 넘어지고, 거인의 체중을 버티며 일어나려 한다.", watch: "보스가 쓰러진 뒤에도 몸을 들어 올릴 여지가 남고, 두 몸이 겹치는 부분이 바뀌어.", steps: ["유적 앞 대치", "보스가 넘어짐", "짓밟기와 기상"] }
  ];
  const earth = ["#e5ba78","#a97145","#815536"];
  const timber = ["#dfb178","#9e6947","#744933"];
  const stone = ["#d1caaa","#939786","#676f65"];
  const steel = ["#a4c7c6","#658897","#405866"];
  const G = () => window.G;

  function poly(c, points, color, outline) {
    c.beginPath();
    points.forEach(([x,y],i) => i ? c.lineTo(x,y) : c.moveTo(x,y));
    c.closePath(); c.fillStyle=color; c.fill();
    if (outline) { c.lineWidth=1.2; c.strokeStyle=outline; c.stroke(); }
  }
  function line(c,points,color,width=2) {
    c.beginPath();
    points.forEach(([x,y],i)=>i?c.lineTo(x,y):c.moveTo(x,y));
    c.strokeStyle=color; c.lineWidth=width; c.lineJoin="round"; c.lineCap="round"; c.stroke();
  }
  function ellipse(c,x,y,rx,ry,fill,rot=0) {
    c.beginPath(); c.ellipse(x,y,rx,ry,rot,0,Math.PI*2); c.fillStyle=fill;c.fill();
  }
  function at(c,x,y,s,fn,r=0) { c.save(); c.translate(x,y); c.scale(s,s); if(r)c.rotate(r); fn(); c.restore(); }
  function iso(x,y,z=0) { return [(x-y)*.88,(x+y)*.43-z]; }
  function box(c,x,y,z,w,d,h,colors) {
    const a=iso(x,y,z+h), b=iso(x+w,y,z+h), n=iso(x+w,y+d,z+h), e=iso(x,y+d,z+h);
    poly(c,[e,n,iso(x+w,y+d,z),iso(x,y+d,z)],colors[1]);
    poly(c,[n,b,iso(x+w,y,z),iso(x+w,y+d,z)],colors[2]);
    poly(c,[a,b,n,e],colors[0]);
  }
  function scatter(c,x,y,s,seed,pal=stone,count=12) {
    at(c,x,y,s,()=>{ for(let i=0;i<count;i++){const a=i*2.39996+seed,rad=7+(i*23%53); const tx=Math.cos(a)*rad,ty=Math.sin(a)*rad*.37;
      at(c,tx,ty,1,()=>box(c,0,0,0,4+(i*3%10),3+(i*7%8),3+(i*17%9),pal)); }});
  }
  function plume(c,x,y,s,color="#eacb8d") {
    at(c,x,y,s,()=>{ c.globalAlpha*=.43;
      [[-28,-8,17,9],[-12,-16,14,12],[5,-21,13,15],[21,-11,17,10],[33,-7,10,6]].forEach(a=>ellipse(c,...a,color));
      c.globalAlpha*=1.7; for(let i=0;i<8;i++){const a=i*2.4;poly(c,[[Math.cos(a)*37,-25+Math.sin(a)*20],[Math.cos(a)*37+3,-30+Math.sin(a)*20],[Math.cos(a)*37+6,-25+Math.sin(a)*20]],color);}
    });
  }
  function footprint(c,x,y,s,rot=.17) {
    at(c,x,y,s,()=>{ellipse(c,-6,2,12,6,"#342c2348"); ellipse(c,7,-2,9,6,"#342c235b");},rot);
  }
  function fern(c,x,y,s) {
    at(c,x,y,s,()=>{ for(let i=0;i<7;i++){
      const dx=(i-3)*8,dy=-30+Math.abs(i-3)*5;
      line(c,[[0,0],[dx*.48,dy*.68],[dx,dy]],"#566547",2);
      for(let j=1;j<5;j++){const f=j/5, tx=dx*f,ty=dy*(f+.15*(1-f));poly(c,[[tx,ty],[tx-6*(1-f),ty-5],[tx+2,ty+2]],"#64815b");poly(c,[[tx,ty],[tx+5*(1-f),ty-4],[tx,ty+2]],"#86a16a");}
    }});
  }
  function basalt(c,x,y,s,h) {
    at(c,x,y,s,()=>{const top=[[-16,-5],[-3,-12],[12,-8],[18,1],[6,7],[-12,5]];
      for(let i=2;i<6;i++){const a=top[i],b=top[(i+1)%6];poly(c,[[a[0],a[1]-h],[b[0],b[1]-h],b,a],["#655f59","#75736a","#82877a","#8c8979"][i-2]);}
      poly(c,top.map(([a,b])=>[a,b-h]),"#a5a693"); line(c,[[9,-h+7],[7,-h*.58],[12,-h*.5],[10,-2]],"#666d64",1.4);
    });
  }
  function nest(c,x,y,s) {
    at(c,x,y,s,()=>{ellipse(c,0,0,45,16,"#6e6048");ellipse(c,0,-2,34,11,"#877258");
      for(let i=0;i<47;i++){const a=i*.731,rr=30+(i*13%16);const tx=Math.cos(a)*rr,ty=Math.sin(a)*rr*.34;line(c,[[tx-4,ty+3],[tx+5,ty-2]],["#c5ac75","#917751","#ac915d"][i%3],2.3);}
      [[-14,-5,1],[5,-10,.92],[15,0,.82],[-1,1,.8]].forEach(([a,b,r])=>{ellipse(c,a,b-5,7*r,10*r,"#d8d4ae",-.3);ellipse(c,a+1,b-8,2*r,1.8*r,"#a7a580");});
    });
  }
  function hut(c,x,y,s) {
    at(c,x,y,s,()=>{ellipse(c,10,2,42,14,"#343e3933"); ellipse(c,0,-6,32,13,"#ab805b");
      poly(c,[[-37,-11],[-21,-38],[0,-63],[24,-40],[38,-10],[5,0]],"#c59c65");
      poly(c,[[0,-63],[24,-40],[38,-10],[5,0],[11,-20]],"#9e7450");
      for(let i=0;i<10;i++){const xx=-32+i*7;line(c,[[xx*.22,-49],[xx*.65,-30],[xx,-10+Math.abs(xx)*.04]],i%2?"#d6b178":"#ab8354",1.6);}
      poly(c,[[-12,-3],[-2,-24],[9,-2]],"#4e493d");line(c,[[-5,-64],[4,-55],[8,-67]],"#69513c",3);
    });
  }
  function fire(c,x,y,s){at(c,x,y,s,()=>{ellipse(c,0,0,15,5,"#746655");for(let i=0;i<7;i++)ellipse(c,Math.cos(i)*12,Math.sin(i)*4,3,2,"#b3ab93");
    poly(c,[[-8,-2],[-5,-14],[0,-9],[4,-24],[8,-13],[8,-2]],"#ed955b");poly(c,[[-3,-2],[2,-12],[4,-2]],"#f6cb78");});}
  function rack(c,x,y,s){at(c,x,y,s,()=>{line(c,[[-19,0],[-18,-31],[18,-38],[19,-7]],"#745941",3);poly(c,[[-13,-30],[13,-35],[12,-18],[0,-14],[-12,-15]],"#c58861");});}
  function post(c,x,y,s,r=0) {at(c,x,y,s,()=>{poly(c,[[-5,0],[-5,-57],[1,-68],[6,-58],[6,1],[0,3]],"#a5764d");poly(c,[[1,-68],[6,-58],[6,1],[0,3]],"#76573e");line(c,[[-2,-48],[-2,-11]],"#c69b63",1.4);},r);}
  function tower(c,x,y,s){
    at(c,x,y,s,()=>{box(c,-23,-23,0,46,46,78,stone);box(c,-26,-26,75,52,52,8,stone);
      for(let i=0;i<4;i++){box(c,-25+i*14,-25,83,8,8,9,stone);box(c,-25+i*14,18,83,8,8,9,stone);}
      for(let i=1;i<3;i++){box(c,-25,-25+i*14,83,8,8,9,stone);box(c,18,-25+i*14,83,8,8,9,stone);}
      for(let j=0;j<3;j++){line(c,[iso(-23,23,15+j*18),iso(23,23,15+j*18)],"#7c8174",1);line(c,[iso(23,-23,15+j*18),iso(23,23,15+j*18)],"#666e63",1);}
      poly(c,[iso(-4,23,51),iso(2,23,51),iso(2,23,38),iso(-4,23,38)],"#4f5a53");
      line(c,[[0,-83],[0,-119]],"#554b40",2);poly(c,[[1,-116],[22,-111],[16,-107],[0,-106]],"#bf694d");
    });
  }
  function gate(c,x,y,s,state) {at(c,x,y,s,()=>{
    if(state!==2){box(c,-63,-4,0,126,8,66,["#c3af8c","#a18e73","#82776c"]);
      const px=(u,z)=>iso(u,5,z); poly(c,[px(-31,0),px(-31,33),px(-20,46),px(0,52),px(22,45),px(31,32),px(31,0)],"#514d43");
      if(state===0){for(let i=0;i<8;i++){const xx=-30+i*8;poly(c,[px(xx,1),px(xx,43-Math.abs(xx)*.36),px(xx+5,43-Math.abs(xx+5)*.36),px(xx+5,1)],"#8b684a");}line(c,[px(-30,15),px(30,15)],"#5f5d4f",3);}
      else {line(c,[px(-25,39),px(-12,20),px(17,11)],"#eac38c",3); scatter(c,5,4,.7,2);}
    } else {box(c,-64,-4,0,22,8,34,stone);box(c,38,-4,0,27,8,18,stone);scatter(c,4,8,1.2,3);}
  });}
  function house(c,x,y,s,style=0,state=0) {
    at(c,x,y,s,()=>{if(state===2){scatter(c,0,0,.85,style,earth);return;}
      const h=state===1?17:37,roof=style%2?["#bd7d5e","#986149"]:["#778b7a","#596f69"];
      box(c,-24,-16,0,48,32,h,["#d8c7a7","#c5b292","#a69883"]);
      const g=(xx,yy,zz)=>iso(xx,yy,zz);const zr=h+(state?5:22);
      poly(c,[g(-26,-18,h),g(26,-18,h),g(26,0,zr),g(-26,0,zr)],roof[1]);
      poly(c,[g(-26,0,zr),g(26,0,zr),g(26,18,h),g(-26,18,h)],roof[0]);
      if(!state){for(const xx of [-19,-3,16])line(c,[g(xx,16,0),g(xx,16,h)],"#776959",2);
        poly(c,[g(0,16,0),g(0,16,17),g(12,16,17),g(12,16,0)],"#655f53");}
    });
  }
  function transit(c,x,y,s){
    at(c,x,y,s,()=>{for(const i of [-118,0,118]){box(c,i,-6,0,12,15,72,steel);box(c,i-5,-10,66,22,24,8,steel);}
      box(c,-170,-12,74,350,24,8,["#bacdc9","#6b8791","#516772"]);
      line(c,[iso(-169,7,83),iso(178,7,83)],"#d1e4d6",2);
      for(let i=-1;i<3;i++){const j=i*33;box(c,j,-9,83,31,18,16,["#d5e0d8","#b5c8c1","#79979a"]);
       poly(c,[iso(j+2,9,96),iso(j+29,9,96),iso(j+29,9,89),iso(j+2,9,89)],"#526e78");line(c,[iso(j+1,9,87),iso(j+30,9,87)],"#e9a85d",2);}
    });
  }
  function skyscraper(c,x,y,s,h){
    at(c,x,y,s,()=>{box(c,-17,-14,0,34,28,h,steel);box(c,-13,-12,h,26,24,5,steel);
      for(let i=9;i<h-3;i+=10){line(c,[iso(-13,14,i),iso(14,14,i)],"#9bc7c1",2);line(c,[iso(17,-10,i),iso(17,10,i)],"#83b2af",1.5);}
    });
  }
  function machine(c,x,y,s,state){
    at(c,x,y,s,()=>{ellipse(c,4,0,58,15,"#33454d55");
      const lift=state===1?22:0, tilt=state===2?.43:0;
      line(c,[[-18,-63],[-41,-43-lift],[-45,-8-lift]],"#425666",15);line(c,[[-18,-62],[-41,-43-lift],[-45,-8-lift]],"#9cb4b4",6);
      at(c,-46,-lift,1,()=>box(c,-11,-5,0,25,12,9,steel));
      line(c,[[24,-61],[42,-34],[47,-6]],"#536875",17);line(c,[[24,-61],[42,-34],[47,-6]],"#a4b9b8",8);at(c,44,1,1,()=>box(c,-12,-5,0,27,13,9,steel));
      at(c,state===2?20:0,-61,1,()=>{box(c,-29,-18,0,58,36,31,steel);box(c,-14,-12,30,31,24,12,steel);
        poly(c,[iso(-26,18,25),iso(10,18,25),iso(10,18,18),iso(-26,18,18)],"#354e58");
        line(c,[iso(-23,18,22),iso(3,18,22)],"#ffd599",2.8);
        line(c,[[19,-35],[26,-58]],"#526875",2); ellipse(c,26,-59,3,3,"#e6ba75");},tilt);
    });
  }
  function shard(c,x,y,s,r=0,tone=0){
    const colors=tone?["#cfb6ea","#9789c3","#726b9c"]:["#a6d6c8","#78abab","#577e9b"];
    at(c,x,y,s,()=>{poly(c,[[-14,0],[-18,-31],[-7,-61],[7,-77],[14,-47],[11,-4],[0,4]],colors[1]);
      poly(c,[[-18,-31],[-7,-61],[7,-77],[0,-49],[-4,-3],[-14,0]],colors[0]);
      poly(c,[[7,-77],[14,-47],[11,-4],[-4,-3],[0,-49]],colors[2]);
      line(c,[[3,-61],[-1,-46],[-4,-18]],"#def2dd",1.5);},r);
  }
  function alienGate(c,x,y,s){
    at(c,x,y,s,()=>{box(c,-64,-15,0,125,30,9,["#aaa3bf","#74718f","#555a7a"]);
      const ring=[];for(let i=0;i<42;i++){const a=i*Math.PI*2/42;ring.push([Math.cos(a)*61,Math.sin(a)*76+Math.cos(a)*17-81]);}
      line(c,[...ring,ring[0]],"#615977",18);line(c,ring.map(([xx,yy])=>[xx+3,yy-3]).concat([[ring[0][0]+3,ring[0][1]-3]]),"#9f98b4",10);
      for(let i=0;i<42;i+=4){const a=ring[i],b=ring[(i+1)%42];line(c,[a,b],"#c7e9c6",4);}
      for(const xx of [-51,52]){box(c,xx,-5,8,9,10,37,["#d3bdc8","#aaa1b4","#777489"]);}
    });
  }
  function titan(c,x,y,s,pose) {
    at(c,x,y,s,()=>{if(pose===1){c.translate(-7,-8);c.rotate(-1.08);} if(pose===2){c.translate(-4,-4);c.rotate(-.78);}
      shard(c,-22,4,.66,-.35,1);shard(c,20,2,.66,.3,1);
      at(c,0,-39,1,()=>{poly(c,[[-29,5],[-41,-29],[-29,-53],[5,-66],[34,-47],[40,-22],[27,-4]],"#77719f");poly(c,[[-41,-29],[-29,-53],[5,-66],[-4,-41],[-29,5]],"#b6a6cf");poly(c,[[-4,-41],[5,-66],[34,-47],[40,-22],[12,-24]],"#a2a0c0");
        shard(c,-28,-35,.48,-.55,1);shard(c,24,-34,.52,.41,1);line(c,[[-27,-30],[-13,-34],[-4,-34]],"#caeebb",3);});
    });
  }
  function floorTrail(c,points,col="#c1b18e") {
    c.save();c.globalAlpha*=.38;line(c,points,col,17);c.globalAlpha*=1.5;line(c,points,col,2);c.restore();
  }
  function drawScene(c,scene,k) {
    const n=scenes.findIndex(item=>item.id===scene.id);if(n<0)return;
    const g=G(),era=["jurassic","primitive","medieval","future","alien"][Math.floor(n/2)];
    g.world(c,era,12+n);
    const giant=(x,y,s,o={})=>g.giant(c,x,y,s,o);
    const dino=(x,y,s,o={})=>g.dino(c,x,y,s,o);
    const flag=(x,y,t)=>g.tag(c,x,y,t);
    switch(n){
      case 0:{
        floorTrail(c,[[190,219],[346,255],[460,322],[731,390],[846,476]]);
        [[193,254,.8,80],[219,259,1,66],[246,268,.8,55],[766,216,1,77],[801,226,1.15,83],[832,235,1.1,49],[760,241,.85,42],[190,429,1,62],[226,444,1.15,40]].forEach(v=>basalt(c,...v));
        [[285,269,.7],[750,259,.85],[222,465,1.2],[684,420,1],[707,416,.7]].forEach(v=>fern(c,...v));
        dino([583,592,685][k],[329,329,350][k],1.5,{flip:true,pose:k===2?"down":"stand"});
        giant([348,400,414][k],380,1.29,{pose:["stand","lift","strike"][k]});
        g.rock(c,[415,398,610][k],[363,215,349][k],1.12);
        if(k===2){plume(c,620,335,1);g.arrow(c,468,255,584,308,"#f5ba68");}
        flag(218,195,"현무암 길목");break;
      }
      case 1:{
        [[311,285,.92],[675,294,.82],[576,410,1.08],[239,415,.86]].forEach(v=>nest(c,...v));
        [[207,312,.8],[737,316,.9],[628,437,.6],[272,260,.7]].forEach(v=>fern(c,...v));
        const positions=[[[500,324],[575,349],[614,318]],[[540,313],[654,363],[697,300]],[[576,332],[689,384],[706,296]]][k];
        positions.slice(0,1).forEach(([x,y])=>dino(x,y,.56,{flip:false,pose:k===2?"down":"stand"}));
        giant([379,414,461][k],368,[.80,1.32,1.94][k],{pose:k===1?"dash":"stand"});
        positions.slice(1).forEach(([x,y],i)=>dino(x,y,.55+i*.06,{pose:k===1?"dash":i===0&&k===2?"down":"stand"}));
        for(let i=0;i<=k;i++) footprint(c,332+i*54,390+i*4,.72+.17*i);
        flag(564,448,"둥지 · 크기 기준");break;
      }
      case 2:{
        poly(c,[[0,299],[167,267],[323,225],[431,182],[496,188],[312,269],[146,303],[0,345]],"#80aeb0");
        line(c,[[0,342],[148,302],[312,268],[496,188]],"#b6ccaf",4);
        [[246,289,.9],[350,266,.73],[600,307,.91],[713,326,.82]].forEach(v=>hut(c,...v));
        rack(c,321,322,.9);fire(c,468,318,.94);rack(c,635,344,.9);
        giant([397,418,445][k],387,[.72,1.29,1.94][k],{pose:"stand"});
        hut(c,258,383,1.05);hut(c,683,403,1.08);
        flag(681,437,"같은 크기의 움막");break;
      }
      case 3:{
        hut(c,665,244,.9);hut(c,739,273,.75);hut(c,801,254,.67);
        const posts=Array.from({length:13},(_,i)=>[456+i*18,316+i*7]);
        posts.forEach(([x,y],i)=>{const a=k===0?0:k===1?(i<3?[.64,.21,.04][i]:0):i<8?(i<5?1.39:1.22-.27*(i-5)):0;post(c,x,y,.94,a);});
        if(k<2){const a=k===0?0:3;line(c,[[posts[a][0],posts[a][1]-27],[672,373]],"#79583c",4);}
        if(k===2) {scatter(c,516,347,1,6,timber);plume(c,554,350,.61);}
        giant([328,403,458][k],365,1.3,{pose:["stand","strike","dash"][k]});
        flag(665,285,"통나무 목책");break;
      }
      case 4:{
        floorTrail(c,[[285,468],[463,380],[593,301],[776,250]],"#bcaa88");
        at(c,518,267,1,()=>box(c,-100,0,0,100,15,59,stone));
        tower(c,460,273,1.05);gate(c,548,316,1.15,k);tower(c,631,357,1.08);
        at(c,723,391,1,()=>box(c,-100,0,0,100,15,47,stone));
        giant([337,424,492][k],390,[1.2,1.4,1.66][k],{pose:["stand","strike","dash"][k]});
        if(k===1)plume(c,521,317,1.05);
        flag(597,198,"성문과 두 탑");break;
      }
      case 5:{
        floorTrail(c,[[182,207],[366,287],[497,333],[768,435]],"#bdab8b");
        for(const v of [[310,237,.88,0],[415,251,.92,1],[507,273,.9,0],[620,296,.88,1],[708,339,.96,0]])house(c,...v);
        for(const [i,x,y] of [[0,355,341],[1,465,371],[2,577,403],[3,692,438]]){const state=k===0?0:k===1?(i===0?1:0):i<2?2:i===2?1:0;house(c,x,y,1+i*.025,i+1,state);}
        giant([277,361,519][k], [330,354,398][k],1.68,{pose:k===1?"dash":"stand"});
        if(k){plume(c,k===1?358:557,k===1?338:402,.77);footprint(c,k===1?309:458,k===1?337:366,1.23);}
        flag(666,262,"시장 골목");break;
      }
      case 6:{
        [[244,263,.8,89],[310,241,.7,106],[680,225,.85,78],[748,266,1,128],[801,288,.79,83],[705,311,.68,77]].forEach(v=>skyscraper(c,...v));
        transit(c,489,347,1.27);
        giant([407,429,450][k],405,[.68,1.23,2.02][k]);
        flag(636,348,"도심 고가선");break;
      }
      case 7:{
        [[256,251,.7,102],[306,274,.78,83],[715,247,.86,87],[768,263,.8,125]].forEach(v=>skyscraper(c,...v));
        at(c,539,353,1,()=>box(c,-83,-53,0,166,106,7,["#9baea6","#70877f","#536e6c"]));
        g.ring(c,565,354,71,27,k===2?0:-.15,[.15,.58,.9][k]);machine(c,563,348,1.37,k);
        giant([348,378,412][k],393,1.24,{pose:k===2?"strike":"brace"});
        if(k===2)plume(c,622,354,.58);flag(616,219,"중장 보행기");break;
      }
      case 8:{
        [[252,278,.7,-.37,1],[285,267,.56,.14,0],[332,255,.63,.1,0],[705,244,.91,-.1,1],[737,250,.69,.36,0],[795,302,.77,.1,0]].forEach(v=>shard(c,...v));
        for(let i=0;i<4;i++)shard(c,560+i*44,329+i*14,.69+i*.08,k===2?[1.04,.74,.34,.05][i]:.04*i,i%2);
        giant([324,391,407][k],383,1.36,{pose:["lift","strike","stand"][k]});
        shard(c,[336,481,573][k],[271,252,326][k],.54,[.28,1.49,1.1][k],1);
        if(k===1)line(c,[[442,250],[459,247],[470,247]],"#d3c9e7",3);
        if(k===2){plume(c,582,330,.76,"#d8b7e1");scatter(c,586,328,.72,5,["#c9b1d8","#a395bd","#82769f"],9);}
        flag(700,401,"결정 군락");break;
      }
      case 9:{
        alienGate(c,582,269,1.16);
        [[231,256,.7,-.1,1],[255,260,.56,.2,0],[756,282,.78,.1,1],[785,288,.49,.4,0]].forEach(v=>shard(c,...v));
        if(k===0){g.ring(c,587,384,76,27,Math.PI,.31);titan(c,595,379,1.22,0);giant(345,397,1.52,{pose:"brace"});}
        else{g.ring(c,559,383,85,26,Math.PI,.67);titan(c,k===1?584:578,377,1.24,k);giant(k===1?412:516,397,1.56,{pose:k===1?"strike":"brace"});if(k===1)plume(c,521,378,1.1,"#bdb1be");}
        flag(735,235,"환형 유적");break;
      }
    }
  }
  window.giantModules=window.giantModules||{};
  window.giantModules.eras={scenes,draw(c,scene,step){c.save();try{drawScene(c,scene,Math.min(2,Math.max(0,Math.trunc(step))));}finally{c.restore();}}};
})();
