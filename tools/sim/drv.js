<script>
{window.onerror=(m,s,l)=>{document.documentElement.setAttribute('data-err',m+' @'+l)};
const {play,endTurn,alive,calc,CARDS,jumpCh}=WD;const G=k=>WD[k];const log=[];const q=s=>document.querySelector(s);const w=ms=>new Promise(r=>setTimeout(r,ms));
const CH=+(location.hash.slice(1)||1);const STOP=0;const SKIPAT=24;
function incoming(){let s=0;for(const e of alive()){const m=e.moves[e.mi];if(m.atk!=null)s+=calc(e,WD.P,m.atk)*(m.x||1)}return s}
async function myTurn(){for(let g=0;g<30;g++){if(WD.B.busy||!alive().length||WD.P.hp<=0)return;
  const hand=WD.B.hand.map((c,i)=>({i,c,d:CARDS[c.id]})).filter(o=>o.d.c!=null&&o.d.c<=WD.B.energy);if(!hand.length)return;
  const blk=o=>/Block/.test(o.d.d)&&o.d.t!=='atk';
  let pick=hand.find(o=>o.d.t==='pwr')||hand.find(o=>o.d.c===0&&/Draw/.test(o.d.d)&&!blk(o));
  const need=incoming()-WD.P.block;
  if(!pick&&need>0)pick=hand.filter(blk).sort((a,b)=>b.d.c-a.d.c)[0];
  if(!pick)pick=hand.filter(o=>o.d.t==='atk').sort((a,b)=>b.d.c-a.d.c)[0];
  if(!pick)pick=hand.find(o=>!/Smog/.test(o.d.n))||null;if(!pick)return;
  const tgt=alive().sort((a,b)=>a.hp-b.hp)[0];await play(pick.i,pick.d.tg?tgt:undefined);await w(50)}}
(async()=>{try{localStorage.clear();localStorage.setItem('wd-seenIntro','1');localStorage.setItem('wd-seenTut','1');await w(300);
 if(CH>1)jumpCh(CH);else{q('[data-act=start]').click();await w(200)}
 let pend=false,cur=null,hp0=0,turns=0;
 for(let t=0;t<40000;t++){await w(40);if(t%50==0)document.documentElement.setAttribute('data-prog',t+' '+log.slice(-3).join(' | ')+' map='+!q('#map').hidden+' ov='+!q('#ov').hidden+' busy='+(WD.B&&WD.B.busy)+' hp='+WD.P.hp);
  if(!q('#map').hidden){const ns=[...document.querySelectorAll('.mn.avail')];if(!ns.length){log.push('noavail');break}
    const n=ns[Math.floor(Math.random()*ns.length)];cur=[...n.classList].find(c=>c.startsWith('t-')).slice(2);hp0=WD.P.hp;turns=0;n.dispatchEvent(new MouseEvent('click',{bubbles:true}));await w(100);
    pend=['battle','elite','boss'].includes(cur);if(!pend)cur=null;continue}
  if(pend&&WD.B&&WD.B.turn>=1&&alive().length){cur+=':'+WD.B.foes.map(f=>f.key).join('+');pend=false}if(cur&&!pend&&WD.B&&WD.B.foes&&!alive().length){log.push(`${cur} ${hp0}->${WD.P.hp} t${turns}`);cur=null}const ov=q('#ov');
  if(!ov.hidden&&!q('#bossintro')){
    if(q('[data-act=campUp]')){log.push('CLEAR'+(WD.R.ch+1)+' '+WD.P.hp+'/'+WD.P.max+' deck='+WD.R.deck.length);if(CH>1&&STOP){break}q('[data-act=campUp]').click();await w(80);continue}
    if(q('[data-act=nextch]')&&!q('[data-act=rm]')){q('[data-act=nextch]').click();await w(150);continue}
    const h=ov.querySelector('h1,h2');const ht=h?h.textContent:'';
    
    if(/saved/.test(ht)){log.push('WIN');break}
    if(/overrun|Overrun|fell|lost/i.test(ht)||q('[data-act=start]')){log.push(`DIED ${cur} t${turns} hp0=${hp0}`);break}
    const heal=q('[data-act=heal]');if(heal&&WD.P.hp<WD.P.max*.65){heal.click();continue}
    const ug=q('[data-act=upgrade]:not([disabled])');if(ug){ug.click();await w(60);const us=q('[data-act=upsel]');if(us){us.click();await w(60);q('[data-act=upok]').click();await w(60);continue}}
    const picks=[...document.querySelectorAll('[data-act=pick]')];if(picks.length){if(WD.R.deck.length>=SKIPAT&&q('[data-act=skip]')){q('[data-act=skip]').click();await w(60);continue}const l=WD.lean();const pk=picks.find(b=>l&&WD.arch(b.dataset.id)===l)||picks[0];pk.click();await w(60);continue}
    const rms=[...document.querySelectorAll('[data-act=rm]')];if(rms.length){const k=rms.findIndex((b,i)=>/^(lemming-burrow|husky-bite)/.test(WD.R.deck[+b.dataset.i]));(rms[k>=0?k:0]).click();await w(60);continue}
    const p=q('[data-act=pick]')||q('[data-act=up]')||heal||q('[data-act=ev]')||q('[data-act=rm]')||q('[data-act=next]')||q('[data-act=skip]');if(p){p.click();await w(60);continue}
    log.push('stuck:'+ht);break}
  if(WD.B&&!WD.B.busy&&alive().length&&WD.P.hp>0&&q('#map').hidden&&ov.hidden){turns++;await myTurn();if(!WD.B.busy&&alive().length&&WD.P.hp>0){await endTurn()}}
 }
 }catch(e){log.push('EXC '+e+' '+(e.stack||'').slice(0,300))}document.documentElement.setAttribute('data-log',log.join(' | ')+' || deck='+(WD.R?WD.R.deck.length:0));
})();
}</script>
