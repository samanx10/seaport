(() => {
  const hero = document.querySelector('.hero');
  const sky = hero.querySelector('.sky');
  const canvas = document.querySelector('#tide');
  const ctx = canvas.getContext('2d');
  const toggle = document.querySelector('#motion');
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  let paused = reduced.matches, visible = false, timer, routes = [];
  const names = {3000:'Next.js',5173:'Vite',5432:'PostgreSQL',6379:'Redis',27017:'MongoDB'};
  const routePositions = {3000:.23,5173:.5,5432:.77,6379:.84,27017:.92};
  const routeDash = [5,7];
  for(let i=0;i<68;i++){
    const star=document.createElement('i');
    if(i%11===0) star.className='spark';
    star.style.cssText='left:'+(i%2?Math.random()*31:69+Math.random()*31)+'%;top:'+Math.random()*100+'%;animation-delay:-'+Math.random()*8+'s';
    sky.append(star);
  }
  const glints=Array.from({length:155},()=>[Math.random(),.81+Math.random()*.16,Math.random()*7]);
  function draw(){
    const w=canvas.width,h=canvas.height,t=performance.now()/1000;
    ctx.clearRect(0,0,w,h);
    for(const [x,y,p] of glints){
      ctx.fillStyle=Math.abs(x-.46)<.02||x<.18||x>.8?'#ffc47f':'#77bdff';
      ctx.globalAlpha=Math.max(0,Math.sin(t*2+p+x*13))*.67;
      ctx.fillRect(Math.round(w*x+Math.sin(t+p)*6),Math.round(y*h),p*2+1,2);
    }
    ctx.globalAlpha=1;
    ctx.strokeStyle='#ffcc90';
    ctx.setLineDash(routeDash);
    ctx.lineDashOffset=paused?0:-t*22;
    for(const port of routes){
      const x=routePositions[port]*w;
      ctx.beginPath();ctx.moveTo(x,h*.78);ctx.bezierCurveTo(x,h*.91,w*.5,h*.82,w*.5,h);ctx.stroke();
    }
  }
  function sync(){
    clearInterval(timer);
    hero.classList.toggle('paused',paused);
    toggle.textContent=paused?'▷ Play motion':'Ⅱ Pause motion';
    draw();
    if(!paused && visible && !document.hidden) timer=setInterval(draw,65);
  }
  new ResizeObserver(()=>{
    canvas.width=canvas.clientWidth;canvas.height=canvas.clientHeight;draw();
  }).observe(canvas);
  new IntersectionObserver(([entry])=>{visible=entry.isIntersecting;sync()}).observe(hero);
  toggle.onclick=()=>{paused=!paused;sync()};
  reduced.onchange=()=>{paused=reduced.matches;sync()};
  document.addEventListener('visibilitychange',sync);
  addEventListener('portchange',({detail:{selected,shared}})=>{
    routes=shared;
    document.querySelector('#number').textContent=':'+selected;
    document.querySelector('#process').textContent=names[selected]+(shared.includes(selected)?' · Shared':'');
    draw();
  });
  hero.querySelectorAll('[data-dock]').forEach(pin=>pin.onclick=()=>{
    pin.classList.add('peek');
    setTimeout(()=>pin.classList.remove('peek'),1600);
    document.querySelector('#demo').scrollIntoView({behavior:paused?'instant':'smooth'});
  });
  sync();
})();
