function field(title,key,value='',type='text',attrs=''){
 return `<label>${title}<input name="${key}" type="${type}" value="${escapeText(value)}" ${attrs}></label>`
}
function editor(title,body,save,remove){
 modal(`<h2>${title}</h2><form>${body}<p class="warn" id="error"></p>
 <button class="primary">保存</button>${remove?'<button type="button" class="warn" id="remove">删除</button>':''}</form>`)
 const form=detail.querySelector('form')
 form.onsubmit=e=>{
  e.preventDefault()
  const values=Object.fromEntries(new FormData(form))
  for(const k in values)values[k]=values[k].trim()
  const err=save(values)
  if(err)detail.querySelector('#error').textContent=err
  else finish('已保存')
 }
 if(remove)detail.querySelector('#remove').onclick=()=>{
  const confirm=document.createElement('dialog')
  confirm.innerHTML=`<h2>确认删除？</h2><p>记录和相关提醒将一并移除。</p><button>取消</button><button class="warn">确认删除</button>`
  document.body.append(confirm)
  confirm.onclose=()=>confirm.remove()
  confirm.querySelector('button').onclick=()=>confirm.close()
  confirm.lastChild.onclick=()=>{confirm.close();remove();finish('已删除')}
  confirm.showModal()
 }
 return form
}
function editMed(i=-1){
 const m=meds[i]||{art:'jar',date:'2027-12-31'}
 const form=editor(i<0?'新增药品':'编辑药品',
 field('药品名称','name',m.name,'text','required maxlength="60"')+
 `<div class="pair">${field('规格','spec',m.spec)}${field('数量','qty',m.qty)}</div>`+
 field('批号','batch',m.batch)+field('到期日','date',m.date,'date','required max="9999-12-31"')+
 `<p id="hint"></p><div class="types">${['jar','drop','tube'].map((id,k)=>`<label><input type="radio" name="art" value="${id}" ${m.art===id?'checked':''}>${art(id)}${['瓶装','滴剂','软管'][k]}</label>`).join('')}</div>`,
 v=>{
  if(!v.name)return '请输入药品名称'
  meds[i<0?meds.length:i]={...m,...v};filter=0
 },i<0?null:()=>meds.splice(i,1))
 const update=()=>{
  const n=daysLeft({date:form.elements.date.value})
  form.querySelector('#hint').textContent=m.handled?'已处理，不再提醒':!Number.isFinite(n)?'':n<0?'已过期，不会创建提醒':!settings.notify?'通知未开启':n<=settings.days?'已进入提醒期，保存后立即提醒':`提前 ${settings.days} 天提醒，到期日 ${settings.time} 再次提醒`
 }
 form.oninput=update;update()
}
function lines(s){return s.split('\n').map(x=>x.trim()).filter(Boolean)}
function editPlan(i=-1){
 const p=plans[i]||{items:[],time:'08:00'}
 const form=editor(i<0?'制定计划':'编辑用药计划',
 field('计划名称','name',p.name,'text','maxlength="30" placeholder="留空自动命名"')+
 field('每天提醒时间','time',p.time,'time','required')+
 `<label>今天的用药清单 · 每行一种药<textarea name="items" rows="4" required>${escapeText(p.items.map(x=>x.label).join('\n'))}</textarea></label>
 <p id="preview"></p><small>从设定时间起，每 30 分钟提醒一次，直到当天全部打卡或跳过。</small>`,
 v=>{
  const labels=lines(v.items)
  if(!labels.length||labels.length>30||labels.some(x=>x.length>100))return '请输入 1 至 30 项，每项最多 100 字'
  const old=p.items.slice()
  const next={time:v.time,name:v.name||v.time+' 用药',items:labels.map(label=>{
   const j=old.findIndex(x=>x.label===label)
   return j<0?{label,state:0}:old.splice(j,1)[0]
  })}
  plans[i<0?plans.length:i]=next
  plans.sort((a,b)=>a.time.localeCompare(b.time));selected=plans.indexOf(next)
 },i<0?null:()=>{plans.splice(i,1);selected=0})
 form.oninput=()=>{
  const labels=lines(form.elements.items.value)
  form.querySelector('#preview').textContent=`今日预览 · ${labels.length} 项　${labels.join('、')}`
 }
 form.oninput()
}
function preferences(){
 return `<section class="content"><h1>设置</h1><article><div><h2>到期提醒</h2><p>进入提醒期时提醒一次，<br>到期日当天再次提醒。</p></div>
 <form onsubmit="saveSettings(event)"><div class="pair">${field('提前天数','days',settings.days,'number','required min="1" max="30"')}${field('到期日提醒时间','time',settings.time,'time','required')}</div>
 <label class="switch"><input type="checkbox" name="notify" ${settings.notify?'checked':''}>开启通知（模拟）</label>
 <button class="primary">保存设置</button></form></article>
 <article><h2>关于</h2><div><p>药期提醒　1.0.2</p><p>本次演示数据仅在当前页面有效，刷新后重置。不会发出系统通知。</p>
 <button class="link" onclick="privacy()">隐私说明</button>　<button class="link" onclick="resetDemo()">重置演示</button></div></article></section>`
}
function saveSettings(e){
 e.preventDefault()
 const f=e.target.elements
 settings={days:Number(f.days.value),time:f.time.value,notify:f.notify.checked}
 render();message('设置已保存')
}
function privacy(){
 modal('<h2>预览隐私说明</h2><p>请使用虚构药品资料。预览仅在当前浏览器页面内模拟记录和提醒，不申请设备权限。</p><button class="primary" onclick="detail.close()">我知道了</button>')
}
