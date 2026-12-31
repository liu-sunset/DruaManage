const meds=[
  ['维生素 C','jar','2027.01.05','还剩 5 天'],
  ['滴眼液','drop','2027.05.18','有效期至 05.18'],
  ['护手霜','tube','2027.09.30','有效期至 09.30']
]
const slots=['08:00','12:30','20:00'], names=['维生素 C','滴眼液','维生素 C']
const checked=[true,false,false]
let idea=0, shelf=false, focusSlot=1
const icon=path=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${path}"/></svg>`
const art=id=>`<svg aria-hidden="true" class="art" viewBox="${id==='scene'?'-188 -211 376 235':'-125 -210 250 230'}"><use href="#${id}" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" filter="url(#pen)"/></svg>`
function choose(i){idea=i;shelf=i===2;focusSlot=Math.max(0,checked.indexOf(false));render()}
function toggleTheme(){theme.textContent=document.body.classList.toggle('dark')?'浅色模式':'深色模式'}
function mark(i){checked[i]=!checked[i];render()}
function journal(){
  const count=checked.filter(Boolean).length
  return `<div class="content journal"><aside><p>12 月 31 日　星期四</p><h1>今日用药</h1>
    <p>${count===3?'今天都完成了':'还有 '+(3-count)+' 项待打卡'}</p>${art('scene')}</aside>
    <section class="list"><div class="spread"><h2>用药清单</h2><p>${count} / 3 已完成</p></div>
    ${slots.map((t,i)=>`<button class="row" aria-pressed="${checked[i]}" onclick="mark(${i})">
      <time>${t}</time><strong>${names[i]}<small>${checked[i]?'已打卡 · 点击撤销':'待打卡'}</small></strong>
      <span class="check ${checked[i]?'done':''}">${checked[i]?icon('M4 12l5 5L21 5'):''}</span></button>`).join('')}</section></div>`
}
function clock(){
 const ticks=Array.from({length:61},(_,i)=>`<path transform="rotate(${i*3-90} 300 280)" d="M300 20v${i%5?9:22}" stroke-width="${i%5?1:2}"/>`).join('')
 return `<section class="content clock"><p>12 月 31 日　·　今日用药</p>
 <svg class="dial" viewBox="0 0 600 263" fill="none" stroke="currentColor">
 <path d="M40 280a260 260 0 0 1 520 0" fill="var(--sand)" stroke="none"/>${ticks}
 <circle transform="rotate(${[-60,6,68][focusSlot]} 300 280)" cx="300" cy="20" r="10" fill="currentColor"/>
 <g transform="translate(300 112)" stroke-width="3" stroke-linecap="round" filter="url(#pen)">
 ${focusSlot===2?'<path d="M-5-30A29 29 0 1 0 29 6Q-10 10-5-30Z"/>':'<circle r="22"/>'+Array.from({length:12},(_,i)=>`<path transform="rotate(${30*i})" d="M0-33v-10"/>`).join('')}</g></svg>
 <h1>${slots[focusSlot]}</h1><h2>${names[focusSlot]}</h2>
 <button class="primary" onclick="mark(focusSlot)">${checked[focusSlot]?'撤销打卡':'完成打卡'}</button>
 <nav>${slots.map((t,i)=>`<button class="${focusSlot===i?'current':''}" onclick="focusSlot=${i};render()">${t} ${checked[i]?'已完成':''}</button>`).join('')}</nav></section>`
}
function cabinet(){
 return `<section class="content"><div class="spread"><h1>我的药箱</h1><p class="warn">1 件即将到期</p></div>
 <div class="shelf">${meds.map(([name,id,date,status],i)=>`<button class="item" onclick="inspect(${i})">${art(id)}<h2>${name}</h2><p class="${i?'':'warn'}">${i?'有效期至 '+date:status}</p></button>`).join('')}</div></section>`
}
function inspect(i){
 const [name,id,date]=meds[i]
 info.innerHTML=`${art(id)}<h2>${name}</h2><p>有效期至　${date}</p><p>今日计划　${slots.filter((_,j)=>names[j]===name).join('、')||'无'}</p><button class="primary">返回药箱</button>`
 detail.showModal()
}
function render(){
 Array.from(ideas.children).forEach((b,i)=>{b.className=i===idea?'active':'';b.setAttribute('aria-pressed',i===idea)})
 app.className=!shelf&&idea===0?'a':''
 app.innerHTML=`<div class="bar"><div class="brand">${icon('M3 12L12 4a5.6 5.6 0 0 1 8 8l-8 8a6 6 0 0 1-9-8ZM8 8l8 8')}药期提醒</div>
 <nav class="tabs"><button class="${shelf?'':'current'}" onclick="shelf=false;render()">今日</button><button class="${shelf?'current':''}" onclick="shelf=true;render()">药箱</button></nav></div>${shelf?cabinet():idea===1?clock():journal()}`
}
choose(0)
