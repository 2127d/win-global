'use strict';
const $ = id => document.getElementById(id);
const defaults = {layout:'studio',palette:'aurora',mode:'system',source:'sequoia',motion:true,intensity:85,shortcuts:true,widgets:true,reading:true,image:'',tasks:[],links:[],timer:{remaining:1500,end:0}};
const writer = crypto.randomUUID();
let state = structuredClone(defaults), sites = [], saveQueue = Promise.resolve();
function error(message) {$('error').textContent=message;$('error').hidden=false;}
function persist() {
  const snapshot={...structuredClone(state),writer};
  saveQueue=saveQueue.then(()=>browser.storage.local.set({sequoia:snapshot})).catch(e=>error('Could not save your settings: '+e.message));
  return saveQueue;
}
function safeURL(value) {try{const url=new URL(value);return ['https:','http:'].includes(url.protocol)?url.href:null;}catch{return null;}}
function node(tag, text, className) {const element=document.createElement(tag);if(text!==undefined)element.textContent=text;if(className)element.className=className;return element;}
function renderAppearance() {
  for(const key of ['layout','palette','mode','source','motion'])document.body.dataset[key]=String(state[key]);
  document.body.style.setProperty('--intensity',state.intensity/100);
  $('wallpaper').style.backgroundImage=state.source==='image'&&state.image?'url('+JSON.stringify(state.image)+')':'none';
  for(const key of ['layout','mode','source'])$(key).value=state[key];
  $('motion').checked=state.motion;$('motion').disabled=state.source!=='sequoia';
  $('intensity').value=state.intensity;$('intensity-value').textContent=state.intensity+'%';$('intensity').disabled=state.source!=='sequoia';
  $('upload-label').hidden=state.source!=='image';
  for(const section of ['shortcuts','widgets','reading']){$('show-'+section).checked=state[section];$(section+'-section').hidden=!state[section];}
  document.querySelectorAll('.preset').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.palette===state.palette)));
}
function renderSites() {
  $('shortcuts').replaceChildren();
  for(const site of sites.slice(0,8)) {
    const url=safeURL(site.url);if(!url)continue;
    const link=node('a',undefined,'shortcut');link.href=url;
    const icon=node('span',undefined,'shortcut-icon');
    if(site.favicon&&/^(data:image\/|https:\/\/)/.test(site.favicon)) {const image=node('img');image.src=site.favicon;image.alt='';image.addEventListener('error',()=>{icon.textContent=(site.title||new URL(url).hostname)[0].toUpperCase();},{once:true});icon.append(image);}
    else icon.textContent=(site.title||new URL(url).hostname)[0].toUpperCase();
    link.append(icon,node('span',site.title||new URL(url).hostname,'shortcut-label'));$('shortcuts').append(link);
  }
  $('empty-shortcuts').hidden=$('shortcuts').childElementCount>0;
}
function renderTasks() {
  $('tasks').replaceChildren();
  for(const task of state.tasks){
    const li=node('li'),label=node('label'),check=node('input');check.type='checkbox';check.checked=task.done;
    check.onchange=()=>{task.done=check.checked;persist();};label.append(check,node('span',task.text));
    const remove=node('button','×','remove');remove.setAttribute('aria-label','Delete '+task.text);
    remove.onclick=()=>{state.tasks=state.tasks.filter(t=>t.id!==task.id);renderTasks();persist();};
    li.append(label,remove);$('tasks').append(li);
  }
}
function renderLinks() {
  $('reading').replaceChildren();
  for(const item of state.links){
    const url=safeURL(item.url);if(!url)continue;
    const card=node('article',undefined,'reading-card'),link=node('a',item.title);link.href=url;link.append(node('small',new URL(url).hostname));
    const remove=node('button','×','remove');remove.setAttribute('aria-label','Remove '+item.title);remove.onclick=()=>{state.links=state.links.filter(l=>l.id!==item.id);renderLinks();persist();};
    card.append(link,remove);$('reading').append(card);
  }
}
function tick() {
  const now=new Date();$('clock').textContent=now.toLocaleTimeString([],{hour:'numeric',minute:'2-digit'});$('date').textContent=now.toLocaleDateString([],{weekday:'long',month:'long',day:'numeric'});$('zone').textContent=Intl.DateTimeFormat().resolvedOptions().timeZone.replaceAll('_',' ');
  const timer=state.timer;let seconds=timer.end?Math.max(0,Math.ceil((timer.end-Date.now())/1000)):timer.remaining;
  if(timer.end&&seconds===0){timer.end=0;timer.remaining=0;persist();$('timer-status').textContent='Focus complete. Take a break.';}
  $('remaining').textContent=Math.floor(seconds/60).toString().padStart(2,'0')+':'+(seconds%60).toString().padStart(2,'0');
  $('timer-start').textContent=timer.end?'Pause':'Start';$('minutes').disabled=!!timer.end;
}
function setEditor(open){$('appearance').hidden=!open;document.body.classList.toggle('editing',open);$('customize').setAttribute('aria-expanded',String(open));(open?$('close'):$('customize')).focus();}
$('customize').onclick=()=>setEditor(true);$('close').onclick=()=>setEditor(false);
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&!$('appearance').hidden)setEditor(false);});
for(const key of ['layout','mode','source'])$(key).onchange=()=>{state[key]=$(key).value;renderAppearance();persist();};
document.querySelectorAll('.preset').forEach(b=>b.onclick=()=>{state.palette=b.dataset.palette;state.source='sequoia';renderAppearance();persist();});
$('motion').onchange=()=>{state.motion=$('motion').checked;renderAppearance();persist();};
$('intensity').oninput=()=>{state.intensity=Number($('intensity').value);renderAppearance();};$('intensity').onchange=persist;
for(const section of ['shortcuts','widgets','reading'])$('show-'+section).onchange=()=>{state[section]=$('show-'+section).checked;renderAppearance();persist();};
$('image').onchange=async()=>{
  const file=$('image').files[0];if(!file)return;
  if(!['image/png','image/jpeg','image/webp','image/avif'].includes(file.type)||file.size>8*1024*1024){error('Choose a PNG, JPEG, WebP or AVIF image smaller than 8 MB.');return;}
  try{const data=await new Promise((resolve,reject)=>{const r=new FileReader();r.onload=()=>resolve(r.result);r.onerror=reject;r.readAsDataURL(file);});state.image=data;state.source='image';renderAppearance();await persist();}catch{error('Could not load this image.');}
};
$('search').onsubmit=async event=>{event.preventDefault();const query=$('query').value.trim();if(!query)return;try{await browser.search.search({query,disposition:'CURRENT_TAB'});}catch(e){error('Search failed: '+e.message);}};
$('add-task').onsubmit=event=>{event.preventDefault();const text=$('task').value.trim();if(!text)return;if(state.tasks.length>=50){error('Keep up to 50 checklist items.');return;}state.tasks.push({id:crypto.randomUUID(),text,done:false});$('task').value='';renderTasks();persist();};
$('add-link').onsubmit=event=>{event.preventDefault();const url=safeURL($('link-url').value),title=$('link-title').value.trim();if(!url||!title){error('Enter a title and an http or https address.');return;}if(state.links.length>=40){error('Keep up to 40 reading-list links.');return;}state.links.push({id:crypto.randomUUID(),title,url});event.target.reset();renderLinks();persist();};
$('timer-start').onclick=()=>{const timer=state.timer;if(timer.end){timer.remaining=Math.max(0,Math.ceil((timer.end-Date.now())/1000));timer.end=0;}else{if(!timer.remaining)timer.remaining=Number($('minutes').value)*60;timer.end=Date.now()+timer.remaining*1000;}$('timer-status').textContent=timer.end?'Focus time.':'Paused.';tick();persist();};
$('timer-reset').onclick=()=>{state.timer={remaining:Math.min(180,Math.max(1,Number($('minutes').value)||25))*60,end:0};$('timer-status').textContent='One thing at a time.';tick();persist();};
$('minutes').onchange=()=>{const minutes=Math.min(180,Math.max(1,Number($('minutes').value)||25));$('minutes').value=minutes;if(!state.timer.end){state.timer.remaining=minutes*60;tick();persist();}};
document.addEventListener('visibilitychange',()=>{document.body.classList.toggle('paused',document.hidden);if(!document.hidden)tick();});
async function initialize(){
  try{const saved=(await browser.storage.local.get('sequoia')).sequoia;if(saved)state={...defaults,...saved,timer:{...defaults.timer,...saved.timer}};
    sites=await browser.topSites.get({limit:8,includeFavicon:true,newtab:true});
  }catch(e){error('Some saved content could not be loaded: '+e.message);}
  renderAppearance();renderSites();renderTasks();renderLinks();tick();setInterval(()=>{if(!document.hidden)tick();},1000);
  browser.storage.onChanged.addListener((changes,area)=>{if(area==='local'&&changes.sequoia?.newValue&&changes.sequoia.newValue.writer!==writer){state={...defaults,...changes.sequoia.newValue};renderAppearance();renderTasks();renderLinks();tick();}});
}
initialize();
