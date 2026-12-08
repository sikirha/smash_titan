(() => {
  "use strict";

  const scenes = [
    {
      id: "growth-yardstick", title: "같은 숲, 달라진 눈높이",
      summary: "적을 쓰러뜨리고 자란 거인이 처음 지나온 자리에 돌아온다. 같은 고목과 공룡을 화면에 고정해 성장 전후를 비교한다.",
      watch: "공룡의 등, 고목의 가지, 거인의 어깨가 만나는 높이.",
      steps: ["공룡과 마주침", "어깨가 자람", "공룡을 내려다봄"]
    },
    {
      id: "growth-stone", title: "처음 만났던 바위",
      summary: "처음엔 움직이지 않던 바위도 충분히 성장하면 들어 올릴 수 있다. 중간에 조금 밀리는 단계는 검토 제안이다.",
      watch: "바위의 크기와 바닥의 원래 자리는 그대로다.",
      steps: ["꿈쩍하지 않음", "조금 밀어냄", "들어 올림"]
    },
    {
      id: "growth-throw", title: "강 건너 바위 던지기",
      summary: "거인이 들어 올린 바위를 강 건너 공룡에게 던진다. 손을 떠난 바위와 착지점을 한 화면에서 따라가는 장면이다.",
      watch: "투척 전후에 바위의 크기가 유지되고 충격은 맞은 쪽으로 이어진다.",
      steps: ["들고 겨눔", "강 위를 통과", "강 건너 충돌"]
    },
    {
      id: "growth-carry", title: "품에 안은 돌과 머리 위의 돌",
      summary: "검토 제안. 같은 바위를 품에 안을 때와 머리 위로 뻗을 때의 하중 위치와 위험 방향을 비교한다.",
      watch: "바위와 발 사이에 그은 점선, 발밑의 위험 방향.",
      steps: ["양발로 버팀", "몸 가까이 들기", "높이 뻗기"]
    },
    {
      id: "growth-level", title: "어디를 성장시킬까",
      summary: "레벨업으로 상단과 하단 질량을 각각 키우는 선택 화면이다. 두 성장안은 같은 거인에서 출발하는 비교 예시다.",
      watch: "선택한 부위와 추가된 질량의 위치.",
      steps: ["성장 전", "상단 성장안", "하단 성장안"]
    },
    {
      id: "growth-trousers", title: "바지의 무게가 실리는 곳",
      summary: "하단 장비를 천 바지에서 무거운 다리 보호구로 교체한다. 무게가 더해진 부위와 무게중심을 함께 살펴본다.",
      watch: "상단은 그대로이고 하단에 장비 하중이 더해진다.",
      steps: ["천 바지", "보호구 착용", "질량 분포 확인"]
    },
    {
      id: "growth-weapon", title: "손에서 멀어지는 무게",
      summary: "무기에도 질량이 있다. 검토 제안으로, 묵직한 무기를 몸 옆에 세우거나 앞으로 뻗었을 때 균형이 어떻게 달라질지 그렸다.",
      watch: "손과 무기 끝 사이 거리, 발 주변 원의 진한 부분.",
      steps: ["무기 내려놓기", "세워 들기", "앞으로 뻗기"]
    },
    {
      id: "growth-mass", title: "키가 같아도 다른 충돌",
      summary: "키가 같은 두 거인에게 같은 방향의 충격을 준다. 장비로 질량이 늘어난 거인과 가벼운 거인의 밀림 차이를 비교하는 예시다.",
      watch: "두 거인의 키와 충격 조건은 같고 뒤쪽 발자국부터의 거리만 달라진다.",
      steps: ["같은 출발선", "같은 충격", "밀려난 거리"]
    },
    {
      id: "growth-footing", title: "공룡 발밑의 장애물",
      summary: "검토 제안. 아직 들 수 없는 바위가 돌진하는 공룡의 발을 가로막는다. 바위 제자리에서 적의 자세가 바뀐다.",
      watch: "공룡의 발이 먼저 멈추고 상체가 앞으로 향한다.",
      steps: ["돌진 예고", "바위에 걸림", "앞으로 넘어짐"]
    },
    {
      id: "growth-village", title: "발밑으로 작아진 마을",
      summary: "같은 마을에서 성장 전에는 오두막 사이로 걷고, 충분히 커진 뒤에는 발이 닿은 작은 오두막을 부순다.",
      watch: "부서진 집과 걸음 경로 밖에 남은 집의 위치.",
      steps: ["집 사이로 이동", "지붕보다 커짐", "걸음으로 파괴"]
    },
    {
      id: "growth-gate", title: "성문을 통과하는 두 방법",
      summary: "작을 때는 문길이 유일한 통로다. 충분히 커진 거인은 낮은 성벽 구간을 무너뜨려 새 길을 낸다. 붕괴 모양은 연출 예시다.",
      watch: "열려 있던 문길과 거인이 새로 만든 통로.",
      steps: ["문길 찾기", "성벽에 접근", "새 통로 열림"]
    },
    {
      id: "growth-avenue", title: "무너진 도시는 지형이 된다",
      summary: "검토 제안. 미래 도시의 가벼운 구조물이 거인과 부딪혀 쓰러진다. 떨어진 잔해가 다음 이동 경로에 남는다.",
      watch: "도로의 원래 통로, 무너지는 방향, 잔해를 돌아가는 길.",
      steps: ["대로 진입", "구조물 전도", "잔해 옆으로 이동"]
    }
  ];

  const cream = "#ffead0", mint = "#a1f2c2", coral = "#fc996f", gold = "#f8c877";
  const sceneById = new Map(scenes.map((scene, index) => [scene.id, index]));
  const G = () => window.G;

  function poly(ctx, points, fill, outline) {
    ctx.beginPath();
    points.forEach(([x, y], i) => i ? ctx.lineTo(x, y) : ctx.moveTo(x, y));
    ctx.closePath();
    if (fill) { ctx.fillStyle = fill; ctx.fill(); }
    if (outline) { ctx.strokeStyle = outline; ctx.lineWidth = 1.5; ctx.stroke(); }
  }

  function line(ctx, points, color, width = 2, dash = []) {
    ctx.save(); ctx.strokeStyle = color; ctx.lineWidth = width;
    ctx.lineCap = "round"; ctx.lineJoin = "round"; ctx.setLineDash(dash); ctx.beginPath();
    points.forEach(([x, y], i) => i ? ctx.lineTo(x, y) : ctx.moveTo(x, y));
    ctx.stroke(); ctx.restore();
  }

  function oval(ctx, x, y, rx, ry, color) {
    ctx.beginPath(); ctx.ellipse(x,y,rx,ry,0,0,Math.PI*2); ctx.fillStyle=color; ctx.fill();
  }

  function letters(ctx, text, x, y, size = 16, color = cream, align = "left") {
    ctx.fillStyle = color;
    ctx.font = '600 ' + size + 'px "Malgun Gothic", "Apple SD Gothic Neo", sans-serif';
    ctx.textAlign = align; ctx.textBaseline = "middle"; ctx.fillText(text, x, y);
  }

  function card(ctx, x, y, w, h, title) {
    ctx.fillStyle = "rgba(15,34,37,.94)"; ctx.fillRect(x,y,w,h);
    ctx.fillStyle = mint; ctx.fillRect(x,y,4,h);
    letters(ctx,title,x+19,y+22,15);
    line(ctx,[[x+18,y+40],[x+w-18,y+40]],"rgba(225,241,225,.22)",1);
  }

  function box(ctx, x, y, w, d, h, colors) {
    // x,y is the nearest ground corner; edges recede to left and right.
    const a=[x,y], b=[x-w,y-w*.46], c=[x+d-w,y-(w+d)*.46], e=[x+d,y-d*.46];
    const top=([X,Y])=>[X,Y-h];
    poly(ctx,[top(a),top(b),top(c),top(e)],colors[0]);
    poly(ctx,[a,b,top(b),top(a)],colors[1]);
    poly(ctx,[a,e,top(e),top(a)],colors[2]);
    line(ctx,[top(b),top(a),top(e)],"rgba(255,255,255,.22)",1.2);
  }

  function grain(ctx,x,y,size=1) {
    ctx.save(); ctx.translate(x,y); ctx.scale(size,size);
    for (let i=0; i<12; i++) {
      const dx=(i%4)*12-20+(i%3)*3,dy=Math.floor(i/4)*7-8;
      const h=4+(i*7)%9;
      poly(ctx,[[dx-7,dy],[dx-1,dy-h],[dx+9,dy-h*.3],[dx+6,dy+5]],["#866c57","#baa27c","#726052"][i%3]);
      line(ctx,[[dx-1,dy-h],[dx+2,dy-1],[dx+7,dy+2]],"#e1bc85",1);
    }
    ctx.restore();
  }

  function footprints(ctx,x,y,dist,n=4,color="rgba(47,63,55,.36)") {
    for(let i=0;i<n;i++) {
      const f=i/(n-1);
      oval(ctx,x+f*dist,y+Math.sin(i*Math.PI/2)*7,7,3.2,color);
    }
  }

  function trace(ctx,x0,y0,x1,y1,color) {
    line(ctx,[[x0,y0],[x1,y1]],color,2,[6,6]);
    oval(ctx,x0,y0,4,4,color); oval(ctx,x1,y1,4,4,color);
  }

  function flash(ctx,x,y,s=1) {
    for(let i=0;i<8;i++){
      const a=(i+.2)*Math.PI/4;
      line(ctx,[[x+Math.cos(a)*12*s,y+Math.sin(a)*12*s],[x+Math.cos(a)*28*s,y+Math.sin(a)*28*s]],i%2?gold:cream,3);
    }
  }

  function fossilTree(ctx,x,y,scale) {
    ctx.save(); ctx.translate(x,y); ctx.scale(scale,scale);
    G().shadow(ctx,3,3,48,13);
    poly(ctx,[[-34,1],[-9,-28],[-14,-122],[-28,-153],[-22,-159],[-3,-128],[1,-207],[10,-215],[12,-134],[31,-158],[45,-163],[28,-144],[14,-111],[13,-34],[39,0],[14,-8],[0,-5],[-12,-1]],"#6b5844");
    poly(ctx,[[0,-5],[2,-113],[4,-200],[10,-215],[7,-91],[13,-34],[39,0],[10,-13]],"#93846b");
    for(let i=0;i<3;i++) line(ctx,[[-12,-41-i*36],[9,-46-i*36]],"#d1b88a",3);
    ctx.restore();
  }

  function yardstick(ctx,s) {
    const g=G(); g.world(ctx,"jurassic",17);
    fossilTree(ctx,474,343,1.17);
    g.dino(ctx,709,366,1.5,{flip:true});
    const height=[1.0,1.67,2.43][s],x=370;
    g.giant(ctx,x,379,height,{pose:"stand"});
    line(ctx,[[223,379],[223,105]],"rgba(255,241,208,.62)",2);
    [1,1.67,2.43].forEach((h,i)=>{
      const y=379-h*110;
      line(ctx,[[214,y],[i===s?270:235,y]],i===s?gold:cream,i===s?3:1.5);
    });
    g.tag(ctx,183,379-height*110,["처음","성장 중","성장 후"][s]);
    g.tag(ctx,692,418,"같은 공룡");
  }

  function stone(ctx,s) {
    const g=G();g.world(ctx,"primitive",13);
    const bx=[531,568,477][s],by=[379,379,187][s];
    oval(ctx,532,375,64,18,"rgba(80,61,45,.23)");
    line(ctx,[[456,388],[527,412],[605,383]],"rgba(255,230,183,.62)",2,[4,5]);
    if(s===1) {
      line(ctx,[[511,375],[552,386]],"#ad7853",6);
      g.arrow(ctx,470,435,550,435,coral);
    }
    if(s===2) {
      trace(ctx,546,370,546,208,gold);
      g.shadow(ctx,486,375,58,13);
    }
    g.giant(ctx,[444,468,477][s],392,[1.04,1.39,1.75][s],{pose:s===2?"lift":"brace",lean:s===2?0:.35});
    g.rock(ctx,bx,by,1.65);
    g.tag(ctx,659,310,["움직이지 않는 바위","바닥에 남은 자국","이제 들 수 있는 바위"][s]);
  }

  function stream(ctx) {
    poly(ctx,[[375,540],[552,540],[651,338],[637,299],[731,197],[663,195],[571,292],[581,331]],"#6d9c9a");
    poly(ctx,[[389,540],[410,540],[605,326],[597,294],[683,197],[675,197],[585,293],[591,327]],"#abd7bd");
    for(let i=0;i<8;i++) {
      const x=450+i*21, y=511-i*34;
      line(ctx,[[x-9,y+2],[x+4,y],[x+11,y-6]],"rgba(233,237,202,.60)",1.8);
    }
  }

  function throwing(ctx,s) {
    const g=G();g.world(ctx,"jurassic",50);stream(ctx);
    const ax=270,ay=386;
    g.giant(ctx,ax,ay,1.76,{pose:s===0?"lift":"strike",lean:s?.28:-.12});
    g.dino(ctx,735+(s===2?22:0),346,1.15,{flip:true});
    const path=[];
    for(let i=0;i<=30;i++) {
      const t=i/30; path.push([265+436*t,178+110*t-413*t*(1-t)]);
    }
    line(ctx,path,"rgba(255,235,185,.76)",2.3,[3,7]);
    const p=path[[0,16,30][s]];g.rock(ctx,p[0],p[1],.86);
    if(s===2){ flash(ctx,704,284,1.0); g.arrow(ctx,778,319,817,308,coral); }
    g.tag(ctx,461,447,"강 건너 표적");
  }

  function reticle(ctx,x,y,r,color) {
    ctx.beginPath();ctx.arc(x,y,r,0,2*Math.PI);ctx.lineWidth=2;ctx.strokeStyle=color;ctx.stroke();
    line(ctx,[[x-r-4,y],[x+r+4,y]],color,1.5);
    line(ctx,[[x,y-r-4],[x,y+r+4]],color,1.5);
  }

  function carrying(ctx,s) {
    const g=G();g.world(ctx,"jurassic",27);
    const x=448,y=409;
    const bx=[578,488,499][s],by=[408,328,206][s];
    g.ring(ctx,x,y,99,35,.12,[.08,.26,.79][s]);
    g.giant(ctx,x,y,1.81,{pose:["stand","brace","lift"][s],lean:[0,.08,.22][s]});
    g.rock(ctx,bx,by,1.04);
    trace(ctx,bx,by+3,bx,409,gold);
    const cy=[335,314,281][s];reticle(ctx,x+8+s*8,cy,9,mint);
    g.tag(ctx,651,214,["바닥에 놓인 하중","몸 가까이 모인 하중","높아진 하중"][s]);
    line(ctx,[[600,239],[572,246],[bx+17,by-24]],cream,1.5,[3,5]);
  }

  function band(ctx,x,y,width,label,f,color) {
    letters(ctx,label,x,y,14);
    ctx.fillStyle="#425455";ctx.fillRect(x,y+12,width,5);
    ctx.fillStyle=color;ctx.fillRect(x,y+12,width*f,5);
  }

  function level(ctx,s) {
    const g=G();g.world(ctx,"primitive",37);
    const x=533,y=409;
    g.ring(ctx,x,y,106,37,0,.05);
    g.giant(ctx,x,y,2.14,{pose:"stand",upper:s===1?1.25:1,lower:s===2?1.3:1});
    card(ctx,61,146,244,178,"레벨업 · 성장 부위");
    band(ctx,83,213,195,"상단",s===1?.86:.52,s===1?gold:mint);
    band(ctx,83,271,195,"하단",s===2?.86:.52,s===2?gold:mint);
    if (s>0) {
      const yy=s===1?253:352;
      reticle(ctx,x+8,yy,16,gold);line(ctx,[[x+26,yy],[651,yy-20],[690,yy-20]],gold,2);
      g.tag(ctx,751,yy-20,s===1?"상단 질량 증가":"하단 질량 증가");
    } else {g.tag(ctx,711,300,"기본 체형");}
  }

  function greaveIcon(ctx,x,y,sx) {
    ctx.save();ctx.translate(x,y);ctx.scale(sx,sx);
    for(const [dx,dy] of [[-21,-3],[16,3]]) {
      poly(ctx,[[dx-8,dy-28],[dx+9,dy-25],[dx+7,dy+18],[dx-9,dy+20]],"#889fa4");
      poly(ctx,[[dx+2,dy-28],[dx+10,dy-28],[dx+7,dy+18],[dx,dy+16]],"#4e686d");
      for(const h of [-17,-3,10])line(ctx,[[dx-8,dy+h],[dx+8,dy+h+1]],"#dbb378",3);
    }ctx.restore();
  }

  function trousers(ctx,s) {
    const g=G();g.world(ctx,"medieval",71);
    card(ctx,67,98,231,233,"착용 장비 · 하단");
    greaveIcon(ctx,182,200,1.4);
    letters(ctx,s===0?"다리 보호구":"장착한 다리 보호구",181,268,17,cream,"center");
    letters(ctx,s===0?"교체 전":"하단에 무게 추가",181,303,14,s?mint:gold,"center");
    g.giant(ctx,536,401,2.02,{pose:"stand",armor:s?"lower":undefined,lower:s?1.18:1});
    if(s===2){
      trace(ctx,602,279,602,324,gold);g.arrow(ctx,602,281,602,321,gold);
      g.tag(ctx,720,326,"낮아진 무게중심");
    }else g.tag(ctx,708,328,s?"보호구 장착":"천 바지");
  }

  function club(ctx,p,q) {
    const dx=q[0]-p[0],dy=q[1]-p[1],n=Math.hypot(dx,dy),px=-dy/n,py=dx/n;
    const edge=(t,w)=>[p[0]+dx*t+px*w,p[1]+dy*t+py*w];
    poly(ctx,[edge(-.14,5),edge(.47,5),edge(.85,16),edge(1,15),edge(1.08,0),edge(.99,-15),edge(.86,-15),edge(.43,-4),edge(-.14,-4)],"#68462e","#493b31");
    poly(ctx,[edge(.53,-3),edge(.86,-13),edge(1,-11),edge(.95,-6)],"#a98450");
    for(let i=0;i<4;i++)line(ctx,[edge(-.09+.045*i,-4),edge(-.078+.045*i,5)],"#d5bd82",3);
    for(const t of [.69,.89])line(ctx,[edge(t,-11),edge(t+.008,11)],"#8c9e94",4);
  }

  function weapon(ctx,s) {
    const g=G();g.world(ctx,"primitive",81);
    const hand=s===1?[516,311]:[585,275],ground=[595,406],tip=s===0?[693,380]:s===1?[548,172]:[701,261];
    g.ring(ctx,470,405,102,37,-.14,[.03,.26,.79][s]);
    g.giant(ctx,470,402,1.85,{pose:s===2?"strike":s===1?"brace":"stand",lean:s===2?.2:0});
    club(ctx,s===0?ground:hand,tip);
    reticle(ctx,tip[0]-5,tip[1]+3,11,gold);
    trace(ctx,tip[0],tip[1]+17,tip[0],420,cream);
    g.tag(ctx,s===2?743:706,s===2?184:265,["무기 하중 분리","몸 가까운 무기","멀어진 무기 끝"][s]);
  }

  function sameMass(ctx,s) {
    const g=G();g.world(ctx,"medieval",31);
    // Separate two parallel sample lanes without shrinking the opponents.
    for(const [y,heavy] of [[280,false],[436,true]]) {
      const start=437,delta=s===2?(heavy?38:174):0;
      line(ctx,[[start-82,y+30],[771,y+30]],"rgba(245,233,195,.65)",1.8,[5,6]);
      line(ctx,[[start,y+19],[start,y+41]],cream,3);
      g.tag(ctx,258,y-41,heavy?"무거운 장비":"가벼운 장비");
      if(s===2) footprints(ctx,start+8,y+8,Math.max(10,delta-9),heavy?3:6);
      g.giant(ctx,start+delta,y,1.18,{pose:s===0?"stand":"brace",armor:heavy?"lower":undefined,lean:s===1?.24:0});
      if(s===1){g.arrow(ctx,338,y-63,393,y-63,coral);flash(ctx,410,y-60,.66);}
      if(s===2)g.arrow(ctx,start,y+30,start+delta,y+30,heavy?mint:gold);
    }
    g.tag(ctx,735,154,["같은 키 · 같은 위치","같은 방향 · 같은 충격","출발선에서의 거리"][s]);
  }

  function footing(ctx,s) {
    const g=G();g.world(ctx,"jurassic",44);
    const x=[365,541,596][s],rx=576;
    g.giant(ctx,783,336,1.03,{flip:true,pose:"brace"});
    g.ring(ctx,x,373,76,26,0,[.16,.83,.92][s]);
    if(s!==2)g.dino(ctx,x,369,1.73,{pose:"dash"});
    else g.dino(ctx,x+50,386,1.55,{pose:"down"});
    g.rock(ctx,rx,384,.93);
    if(s===0)g.arrow(ctx,417,422,527,420,gold);
    if(s===1){flash(ctx,rx-8,362,.85);g.arrow(ctx,x+18,277,x+75,287,coral);}
    if(s===2){grain(ctx,696,399,.62);g.tag(ctx,616,463,"바위 너머로 넘어진 공룡");}
  }

  function hut(ctx,x,y,s,ruin) {
    ctx.save();ctx.translate(x,y);ctx.scale(s,s);
    G().shadow(ctx,-4,0,37,12);
    if(ruin){grain(ctx,0,0,.97);line(ctx,[[-29,-3],[-9,-21],[11,-3]],"#7e5134",4);ctx.restore();return;}
    box(ctx,1,0,24,26,23,["#b09b78","#997759","#b79266"]);
    poly(ctx,[[-36,-33],[0,-68],[39,-33],[7,-17]],"#aa723f");
    poly(ctx,[[0,-68],[39,-33],[7,-17]],"#c99d58");
    for(let i=0;i<6;i++)line(ctx,[[i*2-4,-59+i*2],[-23+i*11,-30+Math.sin(i/2)*5]],"rgba(233,193,113,.7)",1.2);
    poly(ctx,[[1,-2],[10,-7],[10,-22],[1,-18]],"#443b35");ctx.restore();
  }

  function village(ctx,s) {
    const g=G();g.world(ctx,"primitive",29);
    poly(ctx,[[-25,343],[24,317],[982,423],[1000,485]],"rgba(198,158,114,.75)");
    const homes=[[273,287,.89],[472,308,.87],[689,318,.93],[359,379,1],[554,397,1.06],[737,438,1.18],[191,426,1.18]];
    const gx=[332,429,558][s],gy=[357,368,393][s];
    const entities=homes.map(([x,y,z],i)=>({y,paint:()=>hut(ctx,x,y,z,s===2&&(i===3||i===4))}));
    entities.push({y:gy+2,paint:()=>g.giant(ctx,gx,gy,[.82,1.46,2.04][s],{pose:s===2?"dash":"stand"})});
    footprints(ctx,251,365,Math.max(80,gx-242),s===2?9:4);
    entities.sort((a,b)=>a.y-b.y).forEach(o=>o.paint());
    if(s===2)g.tag(ctx,532,476,"발이 닿은 두 채");
    else g.tag(ctx,664,459,s===0?"오두막 사이의 길":"거인의 다음 걸음");
  }

  function battlement(ctx,x,y,w,d,h) {
    const colors=["#c9bc99","#8a826f","#a7997b"];
    box(ctx,x,y,w,d,h,colors);
    for(let i=0;i<w;i+=22){
      box(ctx,x-i,y-i*.46-h,9,10,9,["#e0cfaa","#a49a81","#b8ad8f"]);
    }
    for(let i=14;i<w;i+=23)line(ctx,[[x-i,y-i*.46-5],[x-i,y-i*.46-17]],"rgba(77,76,65,.42)",1);
    for(let i=14;i<h;i+=15)line(ctx,[[x,y-i],[x-w,y-w*.46-i]],"rgba(88,83,71,.31)",1.1);
  }

  function gate(ctx,s) {
    const g=G();g.world(ctx,"medieval",51);
    const x=460,y=358;
    poly(ctx,[[354,540],[423,540],[631,297],[598,282]],"#bbab84");
    battlement(ctx,x-83,y-38,94,20,58);
    battlement(ctx,x,y,40,35,99);
    battlement(ctx,x+97,y+45,39,35,100);
    // High lintel leaves the ground passage visibly open.
    box(ctx,x+79,y+36-62,91,22,23,["#c4b18e","#8d826b","#aa9a79"]);
    if(s<2)battlement(ctx,x+227,y+105,129,19,56);
    else {grain(ctx,x+169,y+78,1.3);battlement(ctx,x+231,y+107,35,19,52);}
    if(s===0) {g.giant(ctx,480,384,.84,{pose:"stand"}); g.arrow(ctx,423,471,484,400,gold);g.tag(ctx,357,475,"기존 문길");}
    if(s===1) {g.giant(ctx,590,435,1.86,{pose:"brace",lean:.22});g.tag(ctx,726,257,"낮은 성벽 구간");}
    if(s===2) {g.giant(ctx,653,415,2.18,{pose:"dash"});footprints(ctx,552,444,88,6);g.tag(ctx,582,480,"무너진 구간으로 통과");}
  }

  function tower(ctx,x,y,z,rotation=0) {
    ctx.save();ctx.translate(x,y);ctx.rotate(rotation);ctx.scale(z,z);
    box(ctx,0,0,34,33,99,["#a0b8ac","#516c76","#698a8e"]);
    for(let yy=14;yy<97;yy+=12) {
      line(ctx,[[-31,-14-yy],[-1,-yy]],"#bad2bd",2);
      line(ctx,[[4,-2-yy],[29,-13-yy]],"#7eb5ba",2);
    }
    box(ctx,-2,-108,17,19,8,["#b1c0ab","#728c87","#8e9f95"]);
    ctx.restore();
  }

  function avenue(ctx,s) {
    const g=G();g.world(ctx,"future",98);
    poly(ctx,[[0,306],[57,289],[960,440],[960,519]],"#545c64");
    line(ctx,[[40,309],[950,477]],"#b2bdab",2,[20,17]);
    const ts=[[181,256,.84],[337,283,1.0],[493,298,.79],[783,359,1.13],[852,467,1.02],[213,410,1.08]];
    ts.slice(0,4).forEach(t=>tower(ctx,...t));
    if(s===2){
      grain(ctx,601,383,1.8);grain(ctx,660,399,1.1);
      line(ctx,[[485,396],[564,428],[657,442],[736,411]],mint,3,[7,7]);
      g.arrow(ctx,704,424,740,411,mint);
    }
    g.giant(ctx,[397,496,737][s],[355,375,405][s],1.67,{pose:s===1?"strike":"dash"});
    if(s<2)tower(ctx,579,382,.91,s?.68:0);
    if(s===1){flash(ctx,550,316,.75);g.arrow(ctx,626,273,661,297,coral);}
    ts.slice(4).forEach(t=>tower(ctx,...t));
    g.tag(ctx,552,469,["구조물이 서 있는 대로","대로 쪽으로 기울어짐","잔해를 돌아가는 길"][s]);
  }

  const painters=[yardstick,stone,throwing,carrying,level,trousers,weapon,sameMass,footing,village,gate,avenue];
  function draw(ctx,scene,step) {
    const index=sceneById.get(typeof scene==="string"?scene:scene.id);
    if(index==null) return;
    ctx.save();
    try{painters[index](ctx,Math.max(0,Math.min(2,Math.floor(step)||0)));}
    finally{ctx.restore();}
  }
  window.giantModules = window.giantModules || {};
  window.giantModules.growth = {scenes, draw};
})();
