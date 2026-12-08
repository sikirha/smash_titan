(() => {
  'use strict';
  const $ = id => document.getElementById(id);
  const categories={combat:'전투·균형',growth:'성장·장비·지형',eras:'다섯 시대',readouts:'UI 비교',screens:'게임 화면'};
  const labels={all:'전체',screens:categories.screens,combat:categories.combat,growth:categories.growth,eras:categories.eras,readouts:categories.readouts};
  const modules={...window.giantModules,screens:window.giantScreens};
  const records=Object.entries(categories).flatMap(([key,label])=>modules[key].scenes.map(scene=>({key,label,scene,mod:modules[key]})));
  records.forEach((r,i)=>r.no=i+1);
  const images={}, graphicCache=new Map(), filters=new Map(), cards=new Map();
  let group='all', visible=[],current=null,step=0,comparison=false,version=0;
  const num=x=>String(x).padStart(2,'0');
  function element(tag,cl,str){const it=document.createElement(tag); if(cl)it.className=cl;if(str)it.textContent=str;return it}
  function getPicture(theme){
    if(!images[theme])images[theme]=new Promise((resolve,reject)=>{
      const im=new Image();im.onload=()=>resolve(im);im.onerror=()=>reject(new Error('배경 이미지를 불러오지 못했어.'));im.src=(window.atlasImages||{})[theme]||theme+'.webp';
    });return images[theme]
  }
  async function paint(canvas,r,k){
    const ctx=canvas.getContext('2d');
    const pic=r.key==='screens'?await getPicture(r.scene.theme):null;
    const w=canvas.width,h=canvas.height;
    ctx.save();try{ctx.setTransform(w/960,0,0,h/540,0,0);ctx.clearRect(0,0,960,540);
      r.mod.draw(ctx,r.scene,k,pic);
    } finally {ctx.restore()}
    canvas.setAttribute('aria-label',r.scene.title+' · '+r.scene.steps[k]);canvas.dataset.painted=String(k);
  }
  function thumb(r){
    const canvas=graphicCache.get(r);
    if(canvas&&!canvas.dataset.rendering){canvas.dataset.rendering='1';paint(canvas,r,1).catch(err=>{canvas.setAttribute('aria-label',err.message);console.error(err)})}
  }
  const observer='IntersectionObserver' in window?new IntersectionObserver(items=>items.forEach(item=>{
    if(item.isIntersecting){thumb(records[Number(item.target.dataset.n)-1]);observer.unobserve(item.target)}
  }),{rootMargin:'500px'}):null;
  for(const r of records){
    const card=element('button','tile');card.type='button';card.dataset.n=r.no;card.addEventListener('click',()=>openScene(r));
    const pic=element('span','pic'),canvas=element('canvas');canvas.width=480;canvas.height=270;canvas.setAttribute('aria-hidden','true');graphicCache.set(r,canvas);
    pic.append(canvas,element('span','number',num(r.no)));card.append(pic,element('span','meta',r.label),element('b','',r.scene.title));
    $('grid').append(card);cards.set(r,card); if(observer)observer.observe(card);else thumb(r);
  }
  for(const [key,label] of Object.entries(labels)){
    const b=element('button','',label);b.type='button';b.onclick=()=>{group=key;applyFilter()};$('filters').insertBefore(b,$('search'));filters.set(key,b);
  }
  function applyFilter(){
    filters.forEach((b,k)=>b.setAttribute('aria-pressed',k===group));
    const q=$('search').value.trim().toLocaleLowerCase().split(/\s+/).filter(Boolean);
    visible=records.filter(r=>{
      const found=(group==='all'||group===r.key)&&q.every(t=>(r.scene.title+' '+r.scene.summary+' '+r.label+' '+r.scene.steps.join(' ')).toLocaleLowerCase().includes(t));
      cards.get(r).hidden=!found;return found;
    });
    $('empty').hidden=!!visible.length;$('count').textContent=visible.length+'개 목업 · '+visible.length*3+'개 단계 화면';
  }
  function openScene(r){
    current=r;step=0;comparison=false;
    if(!$('viewer').open)$('viewer').showModal();$('viewer').scrollTop=0;updateViewer();
  }
  async function updateViewer(){
    const r=current,k=step,serial=++version;if(!r)return;
    $('info').textContent=num(r.no)+' / '+num(records.length)+'　·　'+r.label;
    $('title').textContent=r.scene.title;$('desc').textContent=r.scene.summary;$('watch').textContent=r.scene.watch;
    const scope=visible.includes(r)?visible:records,idx=scope.indexOf(r);
    $('prev').disabled=idx<=0;$('next').disabled=idx>=scope.length-1;$('position').textContent=(idx+1)+' / '+scope.length;
    $('controls').replaceChildren();
    r.scene.steps.forEach((s,i)=>{
      const b=element('button',i===k&&!comparison?'active':'',num(i+1)+'　'+s);b.type='button';b.setAttribute('aria-pressed',i===k&&!comparison);b.onclick=()=>{step=i;comparison=false;updateViewer()};$('controls').append(b)
    });
    const toggle=element('button','compare'+(comparison?' active':''),comparison?'한 컷 크게 보기':'세 컷 나란히 보기');toggle.type='button';toggle.setAttribute('aria-pressed',comparison);toggle.onclick=()=>{comparison=!comparison;updateViewer()};$('controls').append(toggle);
    $('frame').hidden=comparison;$('allframes').hidden=!comparison;$('allframes').replaceChildren();
    if(comparison){
      for(const [i,s] of r.scene.steps.entries()){
        const f=element('figure'),cn=element('canvas');cn.width=960;cn.height=540;cn.setAttribute('role','img');
        f.append(cn,element('figcaption','',num(i+1)+'　'+s));$('allframes').append(f);await paint(cn,r,i);if(serial!==version)return;
      }
    }else{
      if(r.key==='screens')await getPicture(r.scene.theme);if(serial!==version)return;await paint($('frame'),r,k);
    }
  }
  function page(dir){const scope=visible.includes(current)?visible:records,r=scope[scope.indexOf(current)+dir];if(r)openScene(r)}
  $('close').onclick=()=>$('viewer').close();$('viewer').addEventListener('click',e=>{if(e.target===$('viewer')){const b=$('viewer').getBoundingClientRect();if(e.clientX<b.left||e.clientX>b.right||e.clientY<b.top||e.clientY>b.bottom)$('viewer').close()}});
  $('prev').onclick=()=>page(-1);$('next').onclick=()=>page(1);
  $('search').addEventListener('input',applyFilter);$('start').onclick=()=>{group='screens';$('search').value='';applyFilter();openScene(visible[0])};
  $('viewer').addEventListener('keydown',e=>{if(e.key==='ArrowLeft'||e.key==='ArrowRight'){e.preventDefault();step=(step+(e.key==='ArrowRight'?1:2))%3;comparison=false;updateViewer()}});
  applyFilter();
})();
