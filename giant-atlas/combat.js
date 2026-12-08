(function () {
  'use strict';

  // All positions are screen coordinates on the shared 960 × 540 arena.
  const ink = { push: '#ffad76', move: '#9be5e2', pale: '#f5eccc', enemy: '#b56a48', boss: '#735d84' };
  const G = () => window.G;
  const hero = (c, x, y, s, options = {}) => G().giant(c, x, y, s, options);
  const foe = (c, x, y, s, options = {}) => G().dino(c, x, y, s, { flip: true, color: ink.enemy, ...options });
  const tag = (c, x, y, value) => G().tag(c, x, y, value);
  const arrow = (c, x, y, x2, y2, color = ink.push) => G().arrow(c, x, y, x2, y2, color);
  const ring = (c, x, y, angle, risk, size = 1) => G().ring(c, x, y, 85 * size, 34 * size, angle, risk);
  const at = (step, a, b, d) => [a, b, d][step];

  function poly(c, points, fill, stroke) {
    c.beginPath();
    points.forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y));
    c.closePath();
    if (fill) { c.fillStyle = fill; c.fill(); }
    if (stroke) { c.strokeStyle = stroke; c.lineWidth = 1.5; c.stroke(); }
  }

  function line(c, points, color, width = 2, dash = []) {
    c.save();
    c.beginPath();
    c.strokeStyle = color;
    c.lineWidth = width;
    c.lineJoin = 'round';
    c.lineCap = 'round';
    c.setLineDash(dash);
    points.forEach(([x, y], i) => i ? c.lineTo(x, y) : c.moveTo(x, y));
    c.stroke(); c.restore();
  }

  function ell(c, x, y, rx, ry, color) {
    c.fillStyle = color; c.beginPath();
    c.ellipse(x, y, rx, ry, 0, 0, Math.PI * 2); c.fill();
  }

  function flash(c, x, y, scale = 1) {
    c.save(); c.translate(x, y); c.scale(scale, scale);
    const points = [[-5,-9],[-13,-28],[1,-12],[12,-30],[9,-10],[28,-16],[15,-2],[31,3],[12,7],[15,23],[3,12],[-7,26],[-7,10],[-29,16],[-14,2],[-30,-4]];
    poly(c, points, '#ed714b', '#813c35');
    poly(c, points.map(([a,b])=>[a*.51,b*.51]), '#fff4c5'); c.restore();
  }

  function dust(c, x, y, size = 1, dir = 1) {
    c.save(); c.translate(x,y); c.scale(dir*size,size);
    [[12,-3,8],[23,-8,9],[35,-8,6],[42,-13,3],[50,-9,2]].forEach(([a,b,r]) =>
      ell(c,a,b,r*1.3,r*.58,'rgba(242,224,181,.68)'));
    for (let i=0;i<3;i++) line(c,[[5+i*10,3+i*2],[27+i*12,-1+i*2]],'#b4a888',1.6);
    c.restore();
  }

  function footpath(c, a, b, count = 5) {
    const [x1,y1]=a,[x2,y2]=b;
    c.save(); c.globalAlpha=.74;
    for(let i=0;i<count;i++) {
      const t=(i+.5)/count, x=x1+(x2-x1)*t, y=y1+(y2-y1)*t+(i%2?4:-4);
      ell(c,x,y,8,3.5,'#a6d4cf'); ell(c,x+8,y-2,3,2,'#a6d4cf');
    }
    c.restore();
  }

  function trace(c, x, y, size = 1) {
    c.save(); c.strokeStyle='rgba(170,232,225,.8)'; c.lineWidth=2; c.setLineDash([5,5]);
    c.beginPath(); c.ellipse(x,y,39*size,13*size,0,0,Math.PI*2); c.stroke(); c.restore();
  }

  function slash(c, x, y, scale = 1, flip = false) {
    c.save(); c.translate(x,y); c.scale((flip?-1:1)*scale,scale);
    c.beginPath(); c.moveTo(-31,34); c.quadraticCurveTo(21,21,44,-29);
    c.quadraticCurveTo(41,10,15,27); c.quadraticCurveTo(1,35,-31,34);
    c.fillStyle='#fff2bc'; c.fill(); c.restore();
  }

  function projectile(c, x, y, dx, dy, s) {
    const mag = Math.max(1, Math.hypot(dx,dy));
    for(let i=-1;i<=1;i++) {
      const a=x-dy/mag*i*6, b=y+dx/mag*i*6;
      line(c,[[a-dx*(1-Math.abs(i)*.28),b-dy*(1-Math.abs(i)*.28)],[a,b]],'#ffe9b4',i?1.5:3);
    }
    G().rock(c,x,y+8*s,s);
  }

  function rubble(c,x,y,spread=1) {
    const stones=[[-36,4,.22],[-19,-7,.28],[4,3,.33],[21,-4,.26],[36,5,.19],[10,14,.17],[-30,12,.13]];
    const ordered=stones.slice().sort((a,b)=>a[1]-b[1]);
    ordered.forEach(([a,b,s])=>G().rock(c,x+a*spread,y+b*spread,s));
  }

  function wall(c,x,y,broken=false) {
    c.save(); c.translate(x,y);
    if (broken) rubble(c,0,0,1.25);
    else {
      [[-38,-12],[-19,-6],[0,0],[19,6],[38,12]].forEach(([a,b],i)=>{
        const h=40+(i%2)*12;
        poly(c,[[a-10,b-h],[a+4,b-h-6],[a+22,b-h+1],[a+8,b-h+8]],'#decfa9');
        poly(c,[[a-10,b-h],[a+8,b-h+8],[a+8,b+10],[a-10,b+2]],'#b6a488');
        poly(c,[[a+8,b-h+8],[a+22,b-h+1],[a+22,b+3],[a+8,b+10]],'#827967');
        line(c,[[a-9,b-h*.48],[a+7,b-h*.48+7]],'#8e836f',1);
      });
    }
    c.restore();
  }

  // Each frame resolves an explicit action, pose and result, without randomness.
  const book=[];
  const frames={};
  function add(id,title,summary,watch,steps,theme,draw) {
    const key='combat-'+id;
    book.push({id:key,title,summary,watch,steps});
    frames[key]={theme,draw,seed:41+book.length*13};
  }

  add('recoil','큰 공룡을 때린 작은 거인',
    '거인이 주먹을 내지른다. 공룡은 한 발도 채 밀리지 않고, 거인은 반동으로 뒤까지 미끄러진다.',
    '충돌 전 발자리에 남은 점선과 충돌 후 두 몸의 간격을 비교한다.',
    ['접근','주먹 충돌','반동으로 후퇴'],'jurassic',(c,k)=>{
      const x=at(k,355,421,285), f=at(k,559,559,575);
      if(k===2){trace(c,421,357);trace(c,559,352,2);footpath(c,[405,361],[301,365]);}
      foe(c,f,352,2.12,{pose:k===1?'dash':'stand'});
      hero(c,x,357,1.15,{pose:at(k,'stand','strike','brace'),lean:k===2?-.55:0});
      if(k===1) {slash(c,463,278,.88);flash(c,477,269,.85);}
      if(k===2){dust(c,292,358,1.4);arrow(c,419,400,291,407,ink.move);arrow(c,567,390,601,391);}
      tag(c,at(k,347,347,285),at(k,185,183,176),at(k,'가벼운 거인','앞으로 가격','크게 밀림'));
      tag(c,644,112,at(k,'무거운 공룡','충격을 버팀','조금 밀림'));
    });

  add('plow','성장 후 같은 상대와 충돌',
    '같은 공룡에게 다시 돌진한다. 이번에는 거인의 몸이 버티고 가벼워진 상대가 길게 밀린다.',
    '거인이 성장했을 때 같은 접촉이 전장을 얼마나 다르게 바꾸는지 본다.',
    ['덩치 비교','어깨로 밀기','공룡이 밀려남'],'jurassic',(c,k)=>{
      const x=at(k,305,424,449), f=at(k,551,551,710);
      footpath(c,[204,367],[x-25,357],5);
      if(k===2){trace(c,551,356);arrow(c,550,400,704,399,ink.push);}
      hero(c,x,356,2.02,{pose:at(k,'stand','dash','brace'),lean:k===1?.68:.08});
      foe(c,f,359-(k===2?11:0),1.12,{pose:k===2?'down':'stand'});
      if(k===1){flash(c,508,285,1);dust(c,427,355,1.3,-1);}
      if(k===2)dust(c,689,363,1.4,-1);
      tag(c,k===2?674:618,214,at(k,'다시 만난 공룡','어깨 충돌','긴 밀림 거리'));
    });

  add('cascade','무리 안으로 이어지는 충돌',
    '첫 공룡이 밀려나 옆의 공룡에 부딪힌다. 마지막 공룡은 처음 공격 범위 밖에 있다.',
    '직접 맞은 적과 옆에서 뒤늦게 반응한 적을 구별할 수 있는지 본다.',
    ['비스듬한 대열','첫 적 밀치기','연쇄 충돌'],'primitive',(c,k)=>{
      const lead=at(k,455,475,583), mid=at(k,562,562,653), last=at(k,650,650,733);
      foe(c,last,283,1.02,{pose:k===2?'down':'stand',color:'#a9784c'});
      foe(c,mid,305,1.12,{pose:k===2?'down':'stand',color:'#708265'});
      foe(c,lead,at(k,341,336,318),1.14,{pose:k===2?'dash':'stand'});
      hero(c,at(k,296,383,396),359,1.53,{pose:k===0?'brace':'strike'});
      if(k===1){flash(c,444,275,.8);arrow(c,470,369,552,338);}
      if(k===2){trace(c,455,341);flash(c,625,277,.65);flash(c,705,261,.52);arrow(c,486,363,570,335);arrow(c,633,330,708,306);}
      tag(c,at(k,574,427,702),at(k,155,171,141),at(k,'좁은 대열','첫 접촉','뒤쪽까지 충격 전달'));
    });

  add('side','오른쪽 상체에 맞은 돌',
    '오른쪽에서 날아온 돌이 상체를 친다. 발은 남고 상체가 왼쪽으로 쏠리면서 넘어질 방향이 드러난다.',
    '돌이 날아온 쪽과 위험 원이 진해지는 쪽은 서로 반대다.',
    ['우측에서 접근','상체 피격','왼쪽으로 넘어짐'],'primitive',(c,k)=>{
      ring(c,467,355,Math.PI,at(k,.16,.73,.98),1.2);
      hero(c,at(k,467,467,440),355,1.6,{pose:at(k,'stand','brace','fall'),lean:at(k,0,-.42,-.88),flip:k===2});
      if(k!==2)projectile(c,at(k,652,490,0),at(k,186,220,0),-78,14,.52);
      else G().rock(c,393,336,.52);
      if(k===1)flash(c,488,218,.85);
      if(k===2){arrow(c,447,395,334,397);dust(c,387,348,.85,-1);}
      tag(c,at(k,665,645,329),at(k,139,168,189),at(k,'날아오는 돌','상단 오른쪽에 충돌','넘어질 방향'));
    });

  add('foot','상단이 무거운 거인의 약점',
    '상단 장비를 두른 거인의 발을 작은 적이 옆으로 밀어낸다. 하단이 빠지자 무거운 상체가 뒤늦게 기운다.',
    '발이 움직인 방향과 상체가 넘어지는 방향을 따로 본다.',
    ['상단에 실린 무게','발이 옆으로 밀림','반대쪽으로 기울어짐'],'medieval',(c,k)=>{
      const x=at(k,477,459,435);
      ring(c,x,353,0,at(k,.22,.65,1),1.15);
      if(k>0) trace(c,477,353,1.3);
      hero(c,x,353,1.66,{upper:1.18,armor:'upper',pose:at(k,'stand','brace','fall'),lean:at(k,0,.42,.85)});
      foe(c,at(k,679,516,410),367,.7,{pose:'dash'});
      if(k===1){flash(c,474,335,.66);arrow(c,478,401,400,401,ink.move);}
      if(k===2){footpath(c,[480,370],[428,360],3);arrow(c,466,246,542,256);}
      tag(c,at(k,458,655,652),at(k,128,265,175),at(k,'상단 장비','작은 적의 하단 공격','상체가 오른쪽으로 쏠림'));
    });

  add('dash','대시 중 뒤쪽에서 받은 충격',
    '앞으로 기운 채 달리는 거인의 뒤통수에 돌이 닿는다. 대시로 이미 진해진 원의 앞쪽이 더 위험해진다.',
    '피격 전부터 원의 앞쪽이 진해져 공격 자세의 위험을 예고한다.',
    ['대시 시작','등 뒤에서 피격','앞쪽으로 쓰러짐'],'jurassic',(c,k)=>{
      const x=at(k,402,485,583), y=350;
      ring(c,x,y,0,at(k,.45,.78,1),1.19);
      footpath(c,[180,394],[x-20,362],k+5);
      hero(c,x,y,1.54,{pose:at(k,'dash','dash','fall'),lean:at(k,.45,.72,.95)});
      if(k<2)projectile(c,at(k,227,493,0),at(k,187,208,0),76,9,.43);
      if(k===1)flash(c,493,207,.72);
      if(k===2){arrow(c,578,398,697,397);dust(c,638,358,1.1);}
      tag(c,at(k,309,376,603),at(k,150,142,164),at(k,'앞으로 기운 자세','대시 중 피격','앞쪽 균형 상실'));
    });

  add('ring','위험 원의 방향을 읽는 순간',
    '거인이 오른쪽에서 충격을 받고 왼쪽으로 흔들린다. 다시 발을 디뎌 자세를 되찾으면 원의 진한 부분이 옅어진다.',
    '원에서 진한 쪽은 현재 넘어질 방향이다. 색의 세기를 읽는 방식은 목업 예시다.',
    ['양발로 지지','좌측 위험 증가','균형 회복'],'future',(c,k)=>{
      const x=465;
      ring(c,x,361,Math.PI,at(k,.08,.91,.2),1.55);
      hero(c,x,361,1.49,{pose:k===0?'stand':'brace',lean:at(k,0,-.58,-.1)});
      if(k===1){projectile(c,490,229,-77,13,.42);flash(c,486,232,.65);}
      const rx=at(k,563,343,358);
      line(c,[[rx,371],[rx+(rx>465?41:-41),403],[rx+(rx>465?70:-70),403]],ink.pale,1.5);
      tag(c,rx>465?696:209,403,at(k,'위험 낮음','왼쪽이 가장 불안정','위험 감소'));
    });

  add('stomp','일반 몹을 넘어뜨린 뒤 밟기',
    '서 있는 일반 몹을 먼저 밀어 넘어뜨린다. 길을 따라 전진하는 거인의 다음 발걸음이 쓰러진 적 위에 닿는다.',
    '일반 몹은 넘어짐만으로 사라지지 않는다. 머물러 누르지 않아도 체중을 실은 한 걸음으로 대부분 처리된다.',
    ['진로를 막은 적','발밑에 넘어짐','걸으며 짓밟기'],'jurassic',(c,k)=>{
      const x=at(k,312,407,513);
      footpath(c,[250,401],[x,377],5);
      foe(c,at(k,473,504,518),366,.95,{pose:k===0?'stand':'down'});
      hero(c,x,365,1.72,{pose:at(k,'stand','strike','dash'),lean:k===2?.28:0});
      if(k===1){slash(c,457,290,.7);dust(c,501,370,.92);}
      if(k===2){flash(c,528,354,.51);dust(c,528,365,1.3);arrow(c,548,402,664,401,ink.move);}
      tag(c,k===2?650:575,at(k,225,249,229),at(k,'일반 몹','넘어진 상태','밟고 전진'));
    });

  add('pin','보스의 기상을 막는 체중',
    '쓰러진 보스가 몸을 일으키려 한다. 거인이 체중을 실어 누르는 동안 보스는 바닥에 남고 계속 피해를 받는다.',
    '거인이 자리를 지키는 동안에만 제압이 이어지는 예시다.',
    ['쓰러진 보스','체중 싣기','기상 억제'],'medieval',(c,k)=>{
      foe(c,518,372,2.1,{pose:'down',color:ink.boss});
      hero(c,at(k,330,482,488),at(k,374,347,348),1.62,{pose:at(k,'stand','dash','brace'),lean:.12,armor:'lower'});
      if(k>0){arrow(c,556,261,556,312);arrow(c,583,269,583,319);dust(c,529,373,1.05);}
      if(k===2){line(c,[[594,356],[612,345],[623,354],[641,340]],'#e8ba92',2);flash(c,510,343,.4);}
      tag(c,at(k,635,638,654),at(k,233,187,218),at(k,'기상을 노리는 보스','거인의 체중','밟혀 있는 동안 기상 억제'));
    });

  add('escape','가벼운 거인을 떨치는 보스',
    '체구가 작은 거인이 쓰러진 보스 위로 올라선다. 눌러도 충분한 무게가 실리지 않아 보스는 다시 일어난다.',
    '같은 짓밟기라도 두 몸의 상대 질량이 달라지면 결과가 바뀐다.',
    ['보스 위에 올라섬','몸을 일으킴','거인이 밀려남'],'alien',(c,k)=>{
      foe(c,518,367,2.27,{pose:k===0?'down':'stand',color:ink.boss});
      hero(c,at(k,501,472,321),at(k,343,239,360),.95,{pose:at(k,'brace','fall','brace'),lean:at(k,.06,-.65,-.36),flip:k>0});
      if(k>0){arrow(c,606,340,606,258,ink.move);dust(c,552,367,1.21);}
      if(k===2){trace(c,486,353);arrow(c,456,377,342,384);dust(c,323,363,.8);}
      tag(c,at(k,666,656,338),at(k,231,154,207),at(k,'누르기에는 가벼움','버티며 기상','제압 해제'));
    });

  add('recover','플레이어가 넘어진 뒤',
    '거인이 넘어진 뒤 몸을 돌려 무릎을 짚고 일어난다. 이 과정 동안 적이 다가올 시간이 생긴다.',
    '넘어짐이 곧 게임 종료였던 초기 구상은 긴 기상 페널티로 바뀌었다.',
    ['바닥에 넘어짐','무릎을 짚음','다시 일어섬'],'primitive',(c,k)=>{
      foe(c,at(k,706,646,601),309,.93,{pose:'dash',color:'#8d7558'});
      hero(c,437,359,1.73,{pose:at(k,'down','kneel','stand'),lean:at(k,0,.24,0)});
      if(k===0)dust(c,451,359,1.25);
      if(k===1){footpath(c,[701,324],[650,323],3);arrow(c,503,338,491,290,ink.move);}
      if(k===2)ring(c,437,363,0,.1,.98);
      tag(c,at(k,421,404,408),at(k,216,170,129),at(k,'행동이 제한된 거인','기상 도중','자세 회복'));
    });

  add('crush','쓰러진 플레이어 위의 보스',
    '거인이 넘어졌을 때 더 무거운 보스가 다가와 밟는다. 발이 떨어져야 거인이 다시 일어날 틈이 생긴다.',
    '바닥에 누워 있는 시간과 실제로 눌려 기상이 막힌 시간을 구별한다.',
    ['거인이 쓰러짐','보스에게 눌림','발이 떨어짐'],'jurassic',(c,k)=>{
      hero(c,478,364,1.35,{pose:k===2?'kneel':'down',lean:k===2?.29:0});
      foe(c,at(k,689,532,339),360,2.12,{pose:k===1?'stand':'dash',color:ink.boss});
      if(k===1){flash(c,508,346,.49);arrow(c,584,278,584,337);dust(c,485,371,1.06,-1);}
      if(k===2){trace(c,531,359);arrow(c,415,394,306,394,ink.move);}
      tag(c,at(k,486,670,586),at(k,208,214,221),at(k,'쓰러진 플레이어','눌리는 동안 지속 피해','기상할 틈'));
    });

  add('crowd','무리 사이에 열린 통로',
    '여러 일반 몹 중 진로에 선 한 마리가 넘어진다. 거인이 그 위를 밟고 지나가도 양옆의 몹은 남아 있다.',
    '전투에 참여한 적이 많아도 이번 발걸음이 어느 적에 닿았는지 보인다.',
    ['진로 고르기','앞쪽 일반 몹 넘어짐','빈틈으로 전진'],'future',(c,k)=>{
      foe(c,585,267,.76,{color:'#647979'});foe(c,670,292,.85,{color:'#ad8c60'});
      foe(c,439,285,.78,{color:'#647979'});
      foe(c,at(k,527,552,551),353,.98,{pose:k?'down':'stand'});
      footpath(c,[at(k,245,279,332),392],[at(k,328,430,565),374],6);
      hero(c,at(k,333,436,563),362,1.56,{pose:at(k,'stand','strike','dash'),lean:k===2?.44:0});
      foe(c,658,423,.89,{color:'#83815b'});
      if(k===1){slash(c,484,286,.7);dust(c,534,354,.65);}
      if(k===2){dust(c,546,364,1.4,-1);arrow(c,607,374,707,350,ink.move);}
      tag(c,at(k,466,451,581),at(k,120,117,117),at(k,'앞과 뒤에 흩어진 무리','진로의 적을 먼저 밀기','통로 확보'));
    });

  add('wall','밀려난 적과 무너진 성벽',
    '거인이 성벽을 등진 공룡을 밀어낸다. 공룡이 벽에 부딪히면서 처음 주먹이 닿지 않았던 구조물까지 무너진다.',
    '주먹, 밀려난 적, 성벽 순서로 충돌이 전달되는 장면이다.',
    ['성벽 앞 대치','공룡이 밀림','벽이 무너짐'],'medieval',(c,k)=>{
      wall(c,658,330,k===2);
      foe(c,at(k,459,526,641),at(k,358,343,340),1.24,{pose:k===2?'down':'stand'});
      hero(c,at(k,308,391,402),370,1.69,{pose:k?'strike':'brace'});
      if(k===1){flash(c,464,282,.9);arrow(c,537,375,627,350);}
      if(k===2){flash(c,654,302,.85);dust(c,657,344,1.55);G().rock(c,709,293,.22);G().rock(c,679,265,.19);}
      tag(c,at(k,663,559,669),at(k,188,179,180),at(k,'뒤에 있는 성벽','벽 쪽으로 밀림','구조물 충돌'));
    });

  window.giantModules=window.giantModules||{};
  window.giantModules.combat={
    scenes:book,
    draw(c,scene,step) {
      const id=typeof scene==='string'?scene:scene.id;
      const frame=frames[id];
      if(!frame) return;
      c.save();
      try {
        G().world(c,frame.theme,frame.seed);
        frame.draw(c,Math.max(0,Math.min(2,Math.round(step)||0)));
      } finally {c.restore();}
    }
  };
})();
