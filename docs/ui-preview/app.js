const icon=path=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${path}"/></svg>`
const art=id=>`<svg aria-hidden="true" class="art" viewBox="${id==='scene'?'-188 -211 376 235':'-125 -210 250 230'}"><use href="#${id}" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" filter="url(#pen)"/></svg>`
function toggleTheme(){theme.textContent=document.body.classList.toggle("dark")?"浅色模式":"深色模式"}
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
function render(){
 app.className=page===0?'a':''
 app.innerHTML=`<div class="bar"><div class="brand">${icon('M3 12L12 4a5.6 5.6 0 0 1 8 8l-8 8a6 6 0 0 1-9-8ZM8 8l8 8')}药期提醒</div>
 <nav class="tabs">${pages.map((s,i)=>`<button class="${i===page?'current':''}" onclick="go(${i})">${s}</button>`).join('')}</nav></div>
 ${[home,agenda,cabinet,preferences][page]()}`
}
function mark(i,j,state){
 plans[i].items[j].state=state;render()
 message(['已撤销','打卡成功','今日已跳过'][state])
}
const pending=p=>p.items.filter(x=>!x.state).length
function actions(i,j){
 const item=plans[i].items[j]
 return `<div class="actions">${item.state?`<span>${item.state===1?'已打卡':'今日已跳过'}</span><button class="outline" onclick="mark(${i},${j},0)">撤销</button>`:
 `<button class="primary" onclick="mark(${i},${j},1)">完成打卡</button><button onclick="mark(${i},${j},2)">今日跳过</button>`}</div>`
}
function home(){
 const p=plans[selected],left=plans.reduce((n,x)=>n+pending(x),0)
 return `<div class="journal content"><aside><p>12 月 31 日　星期四</p><h1>今日用药</h1>
 <p>${!p?'还没有用药计划':left?`还有 ${left} 项待打卡`:'今天的清单已处理'}</p>${art('scene')}${settings.notify?"":`<button class="link warn" onclick="go(3)">通知未开启 · 去设置</button><br>`}
 <button class="link" onclick="filter=0;go(2)">药箱 · ${meds.filter(m=>['即将过期','已过期'].includes(statusOf(m))).length} 件需留意　→</button></aside>
 <section class="clock">${!p?emptyPlan():`<button class="link" onclick="go(1)">${escapeText(p.name)}　/　查看计划</button>
 ${dial(p.time)}<h1>${p.time}</h1>
 <div class="doses">${p.items.map((x,j)=>`<section><h2>${escapeText(x.label)}</h2>${actions(selected,j)}</section>`).join('')}</div>
 <nav>${plans.map((x,i)=>`<button class="${i===selected?'current':''}" onclick="selected=${i};render()">${x.time}${pending(x)?'':' · 已处理'}</button>`).join('')}</nav>`}</section></div>`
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
