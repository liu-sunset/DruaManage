const icon=path=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${path}"/></svg>`
const art=id=>`<svg aria-hidden="true" class="art" viewBox="${id==='scene'?'-188 -211 376 235':'-125 -210 250 230'}"><use href="#${id}" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" filter="url(#pen)"/></svg>`
let folded=window.innerWidth<760
function toggleTheme(){
 document.body.classList.toggle('dark')
 updateRail()
}
function updateRail(){
 const dark=document.body.classList.contains('dark')
 const themeButton=document.querySelector('#theme')
 themeButton.title=themeButton.ariaLabel=dark?'浅色模式':'深色模式'
 themeButton.innerHTML=icon(dark?'M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0':'M20 15A9 9 0 0 1 9 3a9 9 0 1 0 11 12Z')
}
function togglePanel(){
 folded=!folded
 app.classList.toggle('folded',folded)
 const toggle=document.querySelector('#fold')
 toggle.title=toggle.ariaLabel=folded?'展开今日用药':'收起今日用药'
 toggle.setAttribute('aria-expanded',!folded)
 document.querySelector('#journal').inert=folded
}
function dial(time){
 const [h,m]=time.split(":").map(Number)
 const ticks=Array.from({length:61},(_,i)=>`<path transform="rotate(${i*3-90} 300 280)" d="M300 20v${i%5?9:22}" stroke-width="${i%5?1:2}"/>`).join('')
 return `
 <svg class="dial" viewBox="0 0 600 263" fill="none" stroke="currentColor">
 <path d="M40 280a260 260 0 0 1 520 0" fill="var(--sand)" stroke="none"/>${ticks}
 <circle transform="rotate(${(h+m/60)*7.5-90} 300 280)" cx="300" cy="20" r="10" fill="currentColor"/>
 <g transform="translate(300 112)" stroke-width="3" stroke-linecap="round" filter="url(#pen)">
 ${h>=18||h<6?'<path d="M-5-30A29 29 0 1 0 29 6Q-10 10-5-30Z"/>':'<circle r="22"/>'+Array.from({length:12},(_,i)=>`<path transform="rotate(${30*i})" d="M0-33v-10"/>`).join('')}</g></svg>`
}

const escapeText=s=>String(s??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('"','&quot;')
const pages=['今日','计划','药箱','设置']
let plans,meds,page,selected,filter,settings,timer
function resetDemo(){
 plans=[['晨间','08:00','维生素 C'],['午后','12:30','滴眼液'],['睡前','20:00','护手霜','滴眼液']].map(([name,time,...items],i)=>({name,time,items:items.map(label=>({label,state:i?0:1}))}))
 meds=[['维生素 C','jar','2027-01-05'],['滴眼液','drop','2027-05-18'],['护手霜','tube','2027-09-30']].map(([name,art,date])=>({name,art,date,qty:'1'}))
 settings={days:7,time:'09:00',notify:true}
 selected=1;filter=0;go(0)
}
function message(s){
 clearTimeout(timer);toast.textContent=s
 timer=setTimeout(()=>toast.textContent='',2000)
}
function go(i){page=i;render();window.scrollTo(0,0)}
const paths=[
 'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 7v5l4 2',
 'M6 4h12q2 0 2 2v13q0 2-2 2H6q-2 0-2-2V6q0-2 2-2M8 2v4m8-4v4M4 9h16M9 15l2 2 4-4',
 'M8 7V5q0-2 2-2h4q2 0 2 2v2M5 7h14q2 0 2 2v9q0 2-2 2H5q-2 0-2-2V9q0-2 2-2M12 11v5m-2.5-2.5h5',
 'M3 7h4m4 0h10M3 17h10m4 0h4M11 7a2 2 0 1 1-4 0 2 2 0 1 1 4 0M17 17a2 2 0 1 1-4 0 2 2 0 1 1 4 0'
]
function render(){
 const label=folded?'展开今日用药':'收起今日用药'
 const count=meds.filter(m=>['即将过期','已过期'].includes(statusOf(m))).length
 app.className=(page===0?'today ':'')+(folded?'folded':'')
 app.innerHTML=`<aside class="rail">
 ${page===0?`<button id="fold" aria-expanded="${!folded}" aria-controls="journal" aria-label="${label}" title="${label}" onclick="togglePanel()">${icon('M5 4h14q2 0 2 2v12q0 2-2 2H5q-2 0-2-2V6q0-2 2-2M9 4v16M16 9l-3 3 3 3')}</button>`:''}
 ${page===0?journal():''}
 <nav aria-label="主导航">${pages.map((s,i)=>`<button aria-label="${s}" aria-current="${i===page?'page':'false'}" title="${i===2&&count?count+' 件药品需留意':s}" onclick="go(${i})">${icon(paths[i])}${s}${i===2&&count?`<sup>${count}</sup>`:''}</button>`).join('')}</nav>
 <button id="theme" onclick="toggleTheme()"></button></aside>
 ${[home,agenda,cabinet,preferences][page]()}`
 updateRail()
}
function mark(i,j,state){
 plans[i].items[j].state=state;render()
 message(['已撤销','打卡成功','今日已跳过'][state])
}
const pending=p=>p.items.filter(x=>!x.state).length
function actions(i,j){
 const item=plans[i].items[j]
 return `<div class="actions">${item.state?`<span>${item.state===1?'已打卡':'今日已跳过'}</span><button class="outline" onclick="mark(${i},${j},0)">撤销</button>`:
 `<button class="primary" onclick="mark(${i},${j},1)">完成打卡</button><button class="more" aria-label="更多操作" title="更多操作" onclick="skipMenu(${i},${j})">···</button>`}</div>`
}
function skipMenu(i,j){
 modal(`<h2>${escapeText(plans[i].items[j].label)}</h2><p>跳过后，今天不再提醒这一项。</p><button class="primary" onclick="detail.close();mark(${i},${j},2)">今日跳过</button>`)
}
function journal(){
 const p=plans[selected],left=plans.reduce((n,x)=>n+pending(x),0)
 return `<div id="journal" ${folded?'inert':''}><div><p>12 月 31 日　星期四</p><h1>今日用药</h1>
 <p>${!p?'还没有用药计划':left?`还有 ${left} 项待打卡`:'今天的清单已处理'}</p>${art('scene')}${settings.notify?"":`<button class="link warn" onclick="go(3)">通知未开启 · 去设置</button><br>`}
 </div></div>`
}
function home(){
 const p=plans[selected]
 return `<section class="clock">${!p?emptyPlan():`<p class="period">${escapeText(p.name)}</p>
 ${dial(p.time)}<h1>${p.time}</h1>
 <div class="doses">${p.items.map((x,j)=>`<section><h2>${escapeText(x.label)}</h2>${actions(selected,j)}</section>`).join('')}</div>
 <nav>${plans.map((x,i)=>`<button class="${i===selected?'current':''}" onclick="selected=${i};render()">${x.time}${pending(x)?'':' · 已处理'}</button>`).join('')}</nav>`}</section>`
}
const emptyPlan=()=>`<center><h2>还没有用药计划</h2><button class="primary" onclick="editPlan()">制定计划</button></center>`
function agenda(){
 return `<section class="content"><div class="spread"><h1>每日计划</h1><button class="primary" onclick="editPlan()">＋ 新建计划</button></div>
 ${plans.map((p,i)=>`<article><div><time>${p.time}</time><h2>${escapeText(p.name)}</h2><button class="link" onclick="editPlan(${i})">编辑计划</button></div>
 <div>${p.items.map((x,j)=>`<div class="entry"><strong>${escapeText(x.label)}</strong>${actions(i,j)}</div>`).join('')}</div></article>`).join('')||emptyPlan()}</section>`
}
const daysLeft=m=>(Date.parse(m.date)-Date.parse('2026-12-31'))/86400000
const statusOf=m=>m.handled?'已处理':daysLeft(m)<0?'已过期':daysLeft(m)<=settings.days?'即将过期':'正常'
function cabinet(){
 const filters=['全部','即将过期','已过期','正常','已处理']
 return `<section class="content"><div class="spread"><h1>我的药箱</h1><button class="primary" onclick="editMed()">＋ 新增药品</button></div>
 <nav class="filters">${filters.map((f,i)=>`<button class="${filter===i?'current':''}" onclick="filter=${i};render()">${f}</button>`).join('')}</nav>
 <div class="shelf">${meds.map((m,i)=>{
 const status=statusOf(m)
 if(filter&&status!==filters[filter])return ''
 return `<button class="item" onclick="inspect(${i})">${art(m.art)}<h2>${escapeText(m.name)}</h2><p class="${['正常','已处理'].includes(status)?'':'warn'}">${status==='即将过期'&&daysLeft(m)?'还剩 '+daysLeft(m)+' 天':status} · ${m.date}</p></button>`
 }).join('')||'<p>这里暂无药品</p>'}</div></section>`
}
function modal(s){
 detail.innerHTML=`<button class="close" aria-label="关闭" onclick="detail.close()">×</button>${s}`
 if(!detail.open)detail.showModal()
 detail.scrollTop=0
}
function finish(s){detail.close();render();message(s)}
function inspect(i){
 const m=meds[i]
 modal(`${art(m.art)}<h2>${escapeText(m.name)}</h2><p>${statusOf(m)}　·　有效期至 ${m.date}</p>
 <p>规格　${escapeText(m.spec||'—')}　　数量　${escapeText(m.qty||'—')}</p><p>批号　${escapeText(m.batch||'—')}</p>
 <button class="primary" onclick="editMed(${i})">编辑药品</button>
 <button onclick="meds[${i}].handled=!meds[${i}].handled;finish('状态已更新')">${m.handled?'恢复为未处理':'标记已购新药'}</button>`)
}
resetDemo()
