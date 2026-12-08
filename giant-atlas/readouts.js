(() => {
  "use strict";
  const steps = ["직립", "대시 시작", "뒤에서 피격"];
  const scenes = [
    {id:"hud-ring",title:"균형 표시 A · 그라데이션",summary:"UI 비교안. 같은 대시 장면에서 앞으로 넘어질 위험이 클수록 바닥 원의 앞쪽이 밝고 두꺼워진다.",watch:"뒤에서 돌이 날아와도 밝아지는 부분은 거인이 넘어질 수 있는 앞쪽이야.",steps},
    {id:"hud-hatch",title:"균형 표시 B · 방향 빗금",summary:"UI 비교안. 같은 자세와 충격을 흑백 빗금으로 표현한다. 빗금의 수와 방향으로 위험을 구분한다.",watch:"색을 구분하지 않아도 원의 앞쪽에 모이는 빗금과 촘촘해진 간격을 읽을 수 있어.",steps},
    {id:"hud-footing",title:"균형 표시 C · 자세와 발자국",summary:"UI 비교안. 두 발 사이의 지지 범위와 무게중심의 지면 투영점을 표시한다. 몸이 쏠릴수록 점이 앞발 쪽으로 이동한다.",watch:"상체에서 내려오는 점선 끝의 마름모와 앞발 가장자리 사이의 거리를 봐.",steps},
    {id:"hud-fit",title:"장비창 · 부위별 무게 미리보기",summary:"UI 비교안. 같은 무게의 장비를 다리와 어깨에 번갈아 미리 입혀 본다. 그림과 막대에는 비교용 예시 질량을 썼다.",watch:"총질량이 같아도 추가 무게가 실린 부위만 밝게 강조돼.",steps:["기본 장비", "무거운 바지", "같은 무게의 견갑"]},
    {id:"hud-target",title:"다수전 · 선택한 적만 표시",summary:"UI 비교안. 여러 적 가운데 보고 있는 한 마리의 발밑에만 작은 표식을 붙인다. 다른 몹의 실루엣은 그대로 보인다.",watch:"표적이 바뀌는 동안 주위의 적과 선택한 적이 떨어진 거리를 봐.",steps:["무리 관찰", "가까운 몹 선택", "다음 몹으로 전환"]},
    {id:"hud-pressure",title:"짓밟기 · 기상 가능 표시",summary:"UI 비교안. 보스 몸통에 체중이 실린 상태, 발이 빠지는 중, 발이 떨어진 상태를 접촉 그림과 짧은 말로 구분한다.",watch:"기상 동작이 시작되는 시점과 발밑의 체중 표시가 사라지는 시점이 이어져.",steps:["체중으로 제압", "발을 옮기는 중", "접촉 해제"]}
  ];
  const ink="#253832", paper="#fff2d8",gold="#f2c973",muted="#bdc9b8",graph="#758981";
  function line(c,pts,color,width=2,dash=[]){c.save();c.beginPath();c.setLineDash(dash);pts.forEach(([x,y],i)=>i?c.lineTo(x,y):c.moveTo(x,y));c.strokeStyle=color;c.lineWidth=width;c.lineCap="round";c.lineJoin="round";c.stroke();c.restore();}
  function poly(c,pts,color){c.beginPath();pts.forEach(([x,y],i)=>i?c.lineTo(x,y):c.moveTo(x,y));c.closePath();c.fillStyle=color;c.fill();}
  function oval(c,x,y,rx,ry,fill,stroke,width=2,rotation=0){c.beginPath();c.ellipse(x,y,rx,ry,rotation,0,2*Math.PI);if(fill){c.fillStyle=fill;c.fill();}if(stroke){c.strokeStyle=stroke;c.lineWidth=width;c.stroke();}}
  function panel(c,x,y,w,h,color=ink){c.fillStyle=color;c.beginPath();c.roundRect(x,y,w,h,12);c.fill();}
  function text(c,x,y,v,size=19,color=paper,weight=650){c.fillStyle=color;c.font=weight+" "+size+"px 'Malgun Gothic', sans-serif";c.textAlign="left";c.textBaseline="middle";c.fillText(v,x,y);}
  function diamond(c,x,y,sz,fill){poly(c,[[x,y-sz],[x+sz,y],[x,y+sz],[x-sz,y]],fill);}
  function header(c,name,value){panel(c,38,40,354,60);text(c,58,70,name,18,muted);text(c,197,70,value,22);}
  function gradientRing(c,x,y,rx,ry,k) {
    const risk=[.08,.51,.92][k];
    for(let i=0;i<112;i++){
      const a=(i-.5)*Math.PI*2/112,b=(i+1)*Math.PI*2/112,weight=Math.pow((Math.cos((a+b)/2)+1)/2,4)*risk;
      const edge=6+weight*20;
      function at(t,e=0){return [x+(rx+e)*Math.cos(t),y+(ry+e*.48)*Math.sin(t)];}
      const col=[112,160,144].map((v,j)=>Math.round(v+([255,182,88][j]-v)*weight));
      poly(c,[at(a),at(b),at(b,-edge),at(a,-edge)],"rgb("+col.join(",")+")");
    }
    if(k)poly(c,[[x+rx+11,y],[x+rx-4,y-8],[x+rx-4,y+8]],gold);
  }
  function hatchRing(c,x,y,rx,ry,k){
    oval(c,x,y,rx,ry,null,ink,5);oval(c,x,y,rx,ry,null,paper,2);
    const count=[0,5,11][k];for(let i=0;i<count;i++){const t=(i-(count-1)/2)*.14,xx=x+rx*Math.cos(t),yy=y+ry*Math.sin(t);
      line(c,[[xx-8,yy+8],[xx+7,yy-11]],ink,8);line(c,[[xx-8,yy+8],[xx+7,yy-11]],paper,4);}
    for(let i=0;i<k;i++){const xx=x+rx+8+i*9;line(c,[[xx-4,y-7],[xx+4,y],[xx-4,y+7]],ink,7);line(c,[[xx-4,y-7],[xx+4,y],[xx-4,y+7]],paper,3);}
  }
  function feet(c,x,y,rx,ry,k){
    const a=x-38,b=x+45;
    oval(c,x,y,rx,ry,"#adcbb064","#def1d9ab",2);
    for(const [xx,yy] of [[a,y+2],[b,y-4]]){oval(c,xx,yy,22,10,"#1d3336","#d7dccc",1.6,-.18);oval(c,xx+14,yy-6,10,6,"#1d3336","#d7dccc",1.2);}
    const v=x+[1,31,67][k];line(c,[[v,y-119],[v,y-8]],paper,2,[4,6]);diamond(c,v,y,9,ink);diamond(c,v,y,6,paper);
  }
  function dashCompare(c,n,k){
    const g=window.G;g.world(c,"jurassic",71);
    const x=[347,382,407][k],y=374;
    g.dino(c,664,326,1.16,{flip:true,color:"#687b65"});
    g.giant(c,x,y,1.69,{pose:k?"dash":"stand",lean:[0,.16,.68][k]});
    [gradientRing,hatchRing,feet][n](c,x,y+5,82,31,k);
    if(k===2){g.rock(c,x-15,y-158,.43);line(c,[[x-120,y-175],[x-60,y-162]],paper,3);line(c,[[x-103,y-161],[x-62,y-155]],ink,2);}
    header(c,"자세",["안정","전방 쏠림","전방 위험"][k]);
    const labels=["방향별 위험도","빗금 밀도","지지 범위"];
    panel(c,576,385,347,110);text(c,595,410,labels[n],16,muted);
    if(n===0){gradientRing(c,644,451,44,18,k);text(c,720,450,["고른 균형","앞쪽이 밝아짐","앞쪽이 가장 밝음"][k],19);}
    if(n===1){hatchRing(c,644,451,44,18,k);text(c,720,450,["빗금 없음","빗금 5개","빗금 11개"][k],19);}
    if(n===2){oval(c,647,451,43,14,"#749589",muted,2);oval(c,628,452,10,4,ink);oval(c,673,449,10,4,ink);diamond(c,647+[0,19,35][k],449,7,gold);text(c,720,450,["두 발 사이","앞발 안쪽","지지 범위 끝"][k],19);}
  }
  function garment(c,x,y,k){
    c.save();c.translate(x,y);
    if(k===1){poly(c,[[-29,-24],[30,-24],[26,30],[8,30],[2,-1],[-3,30],[-25,30]],"#9eb8b7");poly(c,[[-29,-24],[30,-24],[29,-15],[-28,-15]],"#553f36");line(c,[[-16,-8],[-16,20]],paper,3);line(c,[[18,-8],[16,20]],paper,3);}
    else if(k===2){poly(c,[[-30,5],[-23,-14],[-2,-27],[25,-15],[32,9],[20,20],[-22,18]],"#a9b9ad");poly(c,[[-30,5],[-2,-12],[25,-15],[32,9],[20,20],[-22,18]],"#71898b");line(c,[[-23,9],[1,0],[23,-1]],paper,3);}
    else {line(c,[[-20,0],[20,0]],graph,3);}
    c.restore();
  }
  function fitting(c,k){
    const g=window.G;g.world(c,"medieval",70);panel(c,465,75,425,374);text(c,493,113,"착용 미리보기",24);
    panel(c,493,144,85,79,"#40564d");garment(c,535,181,k);
    text(c,598,164,["기본 장비","무거운 바지","같은 무게의 견갑"][k],23);text(c,598,200,k?"장비 질량 +20":"추가 질량 없음",17,gold);
    const values=[[50,50],[50,70],[70,50]][k];values.forEach((v,i)=>{const y=266+i*57;text(c,493,y,i?"하단":"상단",18,muted);panel(c,555,y-7,184,14,"#475f55");panel(c,555,y-7,184*v/80,14,i===k%2&&k>0?gold:graph);text(c,760,y,String(v),21);});
    line(c,[[493,369],[856,369]],graph,1);text(c,493,404,"총질량",20);text(c,750,404,k?"120":"100",26,gold);text(c,807,404,"예시",15,muted);
    g.giant(c,286,412,2.48,{armor:k===1?"lower":k===2?"upper":undefined,upper:k===2?1.18:1,lower:k===1?1.2:1});
    g.tag(c,282,452,["기본 자세","하단 장비 착용","상단 장비 착용"][k]);
  }
  function selected(c,x,y){line(c,[[x-43,y-3],[x-51,y+2],[x-40,y+8]],paper,4);line(c,[[x+44,y-3],[x+51,y+2],[x+40,y+8]],paper,4);oval(c,x,y+4,31,7,null,gold,2);}
  function crowd(c,k){const g=window.G;g.world(c,"primitive",74);
    const actors=[[655,258,.88],[505,292,.72],[728,322,.78],[562,361,.95],[685,419,1.04]];
    actors.forEach(([x,y,s],i)=>{if((k===1&&i===3)||(k===2&&i===4))selected(c,x,y);g.dino(c,x,y,s,{flip:true,color:i%2?"#847b64":"#6d8571"});});
    g.giant(c,335,391,1.65,{pose:"brace"});header(c,"선택 표식",["관찰 중","가까운 몹","다음 몹"][k]);
    if(k){const [x,y]=actors[k===1?3:4];diamond(c,x,y-86,10,ink);diamond(c,x,y-86,6,gold);}
  }
  function pressure(c,k){const g=window.G;g.world(c,"alien",70);
    const bossX=490,bossY=365;g.dino(c,bossX,bossY,1.72,{pose:k<2?"down":"stand",flip:true,color:"#847296"});
    const x=[506,527,625][k];g.giant(c,x,[356,360,391][k],1.66,{pose:k===0?"brace":k===1?"dash":"stand"});
    const contactX=[488,512,525][k];if(k<2){for(let i=0;i<3-k;i++){const xx=contactX-12+i*13;line(c,[[xx,359],[xx,369]],paper,3);poly(c,[[xx-4,365],[xx,371],[xx+4,365]],gold);}}
    panel(c,56,74,300,145);text(c,78,102,"보스 기상 상태",17,muted);text(c,78,139,["체중으로 눌림","눌리는 힘 감소","기상 가능"][k],24);
    for(let i=0;i<3;i++){panel(c,79+i*66,174,56,11,i<2-k?gold:"#52635d");}
    text(c,79,201,["몸통 접촉","발끝 접촉","접촉 해제"][k],16,muted);
    if(k===2)g.tag(c,488,414,"보스가 몸을 일으킴");
  }
  window.giantModules.readouts={scenes,draw(c,scene,step){const n=scenes.findIndex(s=>s.id===scene.id),k=Math.max(0,Math.min(2,step|0));c.save();try{if(n<3)dashCompare(c,n,k);else if(n===3)fitting(c,k);else if(n===4)crowd(c,k);else if(n===5)pressure(c,k);}finally{c.restore();}}};
})();
