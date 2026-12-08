(() => {
  "use strict";
  const scenes = [
    {id:"screen-jurassic",theme:"jurassic",title:"공룡 대치 · 균형 HUD",summary:"거인의 발밑에 균형 위험을 표시하는 화면 시안. 앞쪽으로 몸을 기울일수록 진행 방향의 띠가 짙고 길어진다.",watch:"발밑 원의 진한 방향과 우측의 자세 판독기를 함께 비교한다.",steps:["안정 자세","대시 준비","전방 쏠림"]},
    {id:"screen-primitive",theme:"primitive",title:"원시 시대 · 장비 교체",summary:"장비창을 열어 다리 보호구가 하단 질량에 더해지는 과정을 확인한다. 막대 길이는 비교용 예시다.",watch:"착용 전후에 상단 막대는 그대로이고 하단 막대만 달라진다.",steps:["현재 장비","교체 미리보기","착용 결과"]},
    {id:"screen-medieval",theme:"medieval",title:"중세 도시 · 파괴 경로",summary:"성벽 도시의 통행로를 전술 지도에 표시하는 시안. 같은 구역에서 기존 문길, 돌파할 벽, 열린 통로를 차례로 확인한다.",watch:"오른쪽 아래 약도에서 끊겼던 길이 이어지는 순간.",steps:["문길 확인","돌파 지점","새 길 확인"]},
    {id:"screen-future",theme:"future",title:"미래 도시 · 거인 기상",summary:"플레이어가 넘어진 상황의 기상 HUD 시안. 상대 하중으로 기상이 막힌 때와 압박이 풀려 일어날 수 있는 때의 표시를 비교한다.",watch:"누르는 하중과 기상 동작의 진행 상태는 다른 열에 표시된다.",steps:["넘어짐","하중에 눌림","기상 재개"]},
    {id:"screen-alien",theme:"alien",title:"외계 전장 · 보스 제압",summary:"쓰러진 보스를 밟고 있을 때의 상태 판독 시안. 보스가 하중을 이겨내면 일어날 수 있다는 규칙을 체력과 구분해 보여준다.",watch:"누르는 쪽의 하중과 보스가 버티는 힘의 관계, 보스의 기상 신호.",steps:["보스 넘어짐","체중으로 제압","보스 기상"]}
  ];
  const ivory="#f7eed9",dim="#c1c9bb",mint="#8cdbcb",gold="#f4c17d",danger="#f09972";
  const byId=Object.fromEntries(scenes.map((s,i)=>[s.id,i]));
  function rect(c,x,y,w,h,col){c.fillStyle=col;c.fillRect(x,y,w,h);}
  function text(c,s,x,y,size=18,col=ivory,weight=600,align="left"){
    c.font=weight+" "+size+'px "Malgun Gothic","Apple SD Gothic Neo",sans-serif';
    c.textAlign=align;c.textBaseline="middle";c.fillStyle=col;c.fillText(s,x,y);
  }
  function path(c,arr,col,width=1,dash=[]){
    c.save();c.strokeStyle=col;c.lineWidth=width;c.lineJoin="round";c.lineCap="round";c.setLineDash(dash);
    c.beginPath();arr.forEach(([x,y],i)=>i?c.lineTo(x,y):c.moveTo(x,y));c.stroke();c.restore();
  }
  function poly(c,arr,col){
    c.beginPath();arr.forEach(([x,y],i)=>i?c.lineTo(x,y):c.moveTo(x,y));c.closePath();c.fillStyle=col;c.fill();
  }
  function ellipse(c,x,y,rx,ry,col){c.beginPath();c.ellipse(x,y,rx,ry,0,0,Math.PI*2);c.fillStyle=col;c.fill();}
  function disc(c,x,y,r,col){ellipse(c,x,y,r,r,col);}
  function panel(c,x,y,w,h){
    const grad=c.createLinearGradient(x,y,x+w,y+h);
    grad.addColorStop(0,"rgba(19,38,40,.96)");grad.addColorStop(1,"rgba(24,42,42,.92)");
    poly(c,[[x,y],[x+w-12,y],[x+w,y+12],[x+w,y+h],[x+12,y+h],[x,y+h-12]],grad);
    path(c,[[x,y+24],[x,y],[x+43,y]],gold,2);
    path(c,[[x+w-42,y+h],[x+w,y+h],[x+w,y+h-21]],"rgba(201,210,187,.6)",1.3);
  }
  function rule(c,x,y,w){path(c,[[x,y],[x+w,y]],"rgba(244,238,217,.29)");}
  function meter(c,x,y,w,val,col,h=6){
    rect(c,x,y,w,h,"rgba(217,227,209,.21)");
    if(val>0)rect(c,x,y,Math.max(1,w*val),h,col);
  }
  function emblem(c,x,y,i){
    const p=(points,col,width=1.8)=>path(c,points.map(([a,b])=>[x+a,y+b]),col,width);
    poly(c,[[x,y-15],[x+14,y],[x,y+15],[x-14,y]],"rgba(228,216,178,.11)");
    p([[-14,0],[0,-15],[14,0],[0,15],[-14,0]],gold,1);
    if(i===0){p([[-6,6],[-1,-8],[-1,2],[3,-6],[3,3],[7,-4]],ivory);}
    if(i===1){p([[-6,-5],[6,-5],[4,6],[0,9],[-4,6],[-6,-5]],ivory);p([[-2,-5],[0,8]],ivory);}
    if(i===2){p([[-7,7],[-7,-5],[-4,-5],[-4,-2],[-1,-2],[-1,-6],[2,-6],[2,-2],[5,-2],[5,-5],[7,-5],[7,7]],ivory);}
    if(i===3){p([[-7,4],[-4,4],[-1,-5],[2,7],[4,0],[7,0]],ivory);}
    if(i===4){p([[-7,-4],[0,7],[7,-4],[0,1],[-7,-4]],ivory);}
  }
  function top(c,i,era,action){
    panel(c,28,27,274,58);emblem(c,53,56,i);text(c,era,80,55,20);
    const end=80+c.measureText(era).width;
    text(c,"/",end+10,55,16,gold);text(c,action,end+34,55,16,dim);
  }
  function backdrop(c,img) {
    const w=img?.naturalWidth||img?.width, h=img?.naturalHeight||img?.height;
    if(w&&h){const scale=Math.max(960/w,540/h);c.drawImage(img,(960-w*scale)/2,(540-h*scale)/2,w*scale,h*scale);}
    else {rect(c,0,0,960,540,"#48625f");}
    const shade=c.createLinearGradient(0,0,0,540);
    shade.addColorStop(0,"rgba(14,25,28,.28)");shade.addColorStop(.24,"rgba(14,25,28,0)");shade.addColorStop(.7,"rgba(14,25,28,0)");shade.addColorStop(1,"rgba(14,25,28,.26)");
    rect(c,0,0,960,540,shade);
  }
  function footRing(c,s){
    const x=250,y=474,rx=90,ry=25;
    c.save();c.translate(x,y);c.scale(1,ry/rx);
    c.beginPath();c.arc(0,0,rx,0,2*Math.PI);c.lineWidth=6;c.strokeStyle="rgba(14,28,27,.65)";c.stroke();
    c.lineWidth=2;c.strokeStyle="rgba(235,245,220,.77)";c.stroke();
    const breadth=[.24,.76,1.14][s],accent=s?danger:mint;
    for(let j=0;j<28;j++){
      const angle=-breadth+2*breadth*j/28, alpha=1-Math.abs((j+0.5)/14-1);
      c.globalAlpha=.29+.7*alpha;c.lineWidth=(s?5:3)+alpha*(3+s*2);c.strokeStyle=accent;c.beginPath();c.arc(0,0,rx,angle,angle+2*breadth/28+.005);c.stroke();
    }
    c.globalAlpha=1;c.restore();
    if(s)poly(c,[[x+rx+5,y-5],[x+rx+16,y],[x+rx+5,y+5]],accent);
  }
  function jurassic(c,s){
    top(c,0,"쥐라기","공룡 대치");footRing(c,s);
    panel(c,692,380,238,132);text(c,"균형",713,405,17,dim);rule(c,713,423,196);
    const chosen=[mint,gold,danger][s];
    text(c,["안정","전방 기울임","전방 위험"][s],713,450,24,chosen);
    const cx=882,cy=451;
    c.beginPath();c.ellipse(cx,cy,23,14,0,0,Math.PI*2);c.strokeStyle=dim;c.lineWidth=1.5;c.stroke();
    ellipse(c,cx,cy,3,3,dim);ellipse(c,cx+[0,9,20][s],cy,5,5,chosen);
    meter(c,713,484,196,[.11,.52,.88][s],chosen);
  }
  function greaves(c,x,y){
    for(const [sx,sy] of [[-12,-3],[12,2]]){
      const px=x+sx,py=y+sy;
      poly(c,[[px-9,py-22],[px+8,py-24],[px+6,py+18],[px-8,py+22]],"#a2c0ba");
      poly(c,[[px+1,py-23],[px+8,py-24],[px+6,py+18],[px-1,py+19]],"#617e7c");
      [-13,4].forEach(off=>path(c,[[px-8,py+off],[px+7,py+off-2]],gold,3));
    }
  }
  function primitive(c,s){
    top(c,1,"원시 시대","장비");
    const x=632,y=135,w=298,h=372;panel(c,x,y,w,h);
    text(c,"하단 장비",x+23,y+29,22);rule(c,x+23,y+53,w-46);
    poly(c,[[x+60,y+68],[x+95,y+89],[x+95,y+126],[x+60,y+147],[x+25,y+126],[x+25,y+89]],"#415a57");
    greaves(c,x+61,y+109);text(c,["천 바지","다리 보호구","다리 보호구"][s],x+112,y+96,20);
    text(c,["착용 중","교체 미리보기","착용 완료"][s],x+112,y+128,16,s===1?gold:mint);
    rule(c,x+23,y+164,w-46);
    text(c,"부위별 질량",x+23,y+193,16,dim);
    text(c,"상단",x+23,y+231,17);meter(c,x+91,y+229,181,.57,mint);
    text(c,"하단",x+23,y+274,17);meter(c,x+91,y+272,181,s===2?.80:.45,mint);
    if(s===1){rect(c,x+91+181*.45,y+272,181*.35,6,gold);path(c,[[x+91+181*.45,y+268],[x+91+181*.45,y+282]],ivory,1.5);}
    rule(c,x+23,y+312,w-46);text(c,["현재 질량 분포","하단에 하중 추가 예정","하단에 하중 추가됨"][s],x+23,y+342,16,s===1?gold:dim);
  }
  function medieval(c,s){
    top(c,2,"중세 도시","성벽 구역");
    const x=633,y=281,w=297,h=226;panel(c,x,y,w,h);
    text(c,"성벽 통행도",x+20,y+25,19);rule(c,x+20,y+46,w-40);
    c.save();c.translate(x+20,y+56);
    for(const [bx,by] of [[4,19],[41,3],[177,9],[191,78],[12,76],[65,67]]){
      poly(c,[[bx,by+8],[bx+13,by],[bx+35,by+9],[bx+21,by+17]],"#65746d");
      poly(c,[[bx,by+8],[bx+21,by+17],[bx+21,by+22],[bx,by+13]],"#4c5e59");
    }
    // The guide plane uses the same wall and map coordinates for all three states.
    const wall=[[[24,39],[86,62]],[[111,73],[141,85]],[[155,90],[230,118]]];
    wall.forEach(pair=>path(c,pair,ivory,6));
    if(s<2)path(c,[[141,85],[155,90]],s===1?danger:ivory,6);
    const route=s===0?[[30,111],[55,101],[100,66],[122,41]]:s===1?[[71,126],[113,108],[149,89]]:[[71,126],[113,108],[149,89],[182,65],[201,51]];
    path(c,route,s===1?gold:mint,3,[5,5]);
    const [px,py]=route[route.length-1];
    if(s===1){path(c,[[px-5,py-5],[px+5,py+5]],gold,2.4);path(c,[[px+5,py-5],[px-5,py+5]],gold,2.4);}
    else poly(c,[[px+4,py-5],[px+2,py+4],[px-5,py]],mint);
    c.restore();
    text(c,["기존 문길","돌파 지점","열린 통로"][s],x+20,y+201,17,s===1?gold:mint);
  }
  function joint(c,pts,col,width){path(c,pts,col,width);pts.forEach(p=>disc(c,p[0],p[1],width*.57,col));}
  function posture(c,x,y,s,col){
    const a=s===0?[[18,12],[1,12],[-20,15]]:s===1?[[20,16],[1,16],[-19,16]]:[[9,-8],[-3,7],[-19,17]];
    const p=a.map(([xx,yy])=>[x+xx,y+yy]);
    joint(c,p,col,6);const [h,hip,foot]=p;
    joint(c,[[hip[0],hip[1]],[hip[0]-1,hip[1]-7],[foot[0],foot[1]]],col,3.3);
    joint(c,[[h[0]-4,h[1]],[h[0]+1,h[1]+7],[h[0]+13,h[1]+7]],col,3);
    disc(c,h[0]+5,h[1]-5,5,col);path(c,[[x-27,y+24],[x+33,y+24]],dim);
  }
  function future(c,s){
    top(c,3,"미래 도시","기상");
    const x=30,y=335,w=369,h=171;panel(c,x,y,w,h);text(c,"플레이어",x+21,y+25,17,dim);
    text(c,["넘어짐","기상 억제","기상 재개"][s],x+21,y+61,26,s===1?danger:ivory);posture(c,x+292,y+46,s,s===1?danger:mint);
    rule(c,x+21,y+88,w-42);text(c,"누르는 하중",x+21,y+112,16,dim);meter(c,x+140,y+110,205,[.08,.88,.21][s],s===1?danger:gold);
    text(c,"기상 동작",x+21,y+144,16,dim);meter(c,x+140,y+142,205,[.09,.09,.6][s],mint);
  }
  function alien(c,s){
    top(c,4,"외계 전장","보스 제압");
    const x=506,y=29,w=424,h=87;panel(c,x,y,w,h);text(c,"보스",x+20,y+23,16,gold);
    text(c,["넘어짐","눌림","기상 중"][s],x+w-21,y+23,16,s===1?gold:mint,600,"right");
    text(c,"체력",x+20,y+56,16,dim);meter(c,x+78,y+54,322,[.75,.67,.64][s],danger,6);
    const xx=565,yy=352;panel(c,xx,yy,365,155);
    text(c,"하중과 저항",xx+20,yy+25,20);rule(c,xx+20,yy+46,325);
    text(c,"누르는 하중",xx+20,yy+73,16,dim);meter(c,xx+143,yy+70,200,[.06,.83,.78][s],gold,6);
    text(c,"보스의 저항",xx+20,yy+104,16,dim);meter(c,xx+143,yy+101,200,[.24,.49,.94][s],mint,6);
    text(c,["제압 기회","기상 억제 중","저항이 하중을 넘음"][s],xx+20,yy+134,16,s===2?mint:ivory);
  }
  const renders=[jurassic,primitive,medieval,future,alien];
  function draw(ctx,scene,step,image) {
    const i=byId[typeof scene==="string"?scene:scene.id];
    if(i==null)return;
    ctx.save();
    try{backdrop(ctx,image);renders[i](ctx,Math.max(0,Math.min(2,Math.floor(step)||0)));}
    finally{ctx.restore();}
  }
  window.giantScreens={scenes,draw};
})();
