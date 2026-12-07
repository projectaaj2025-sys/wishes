const dialog=document.querySelector('#list-dialog');
const createForm=document.querySelector('#create-form');
const wishForm=document.querySelector('#wish-form');
const wishesEl=document.querySelector('#wishes');
const shareButton=document.querySelector('#copy-list');
const shareResult=document.querySelector('#share-result');
let list, guest=false, example=false;
function save(){if(!guest&&!example)localStorage.setItem('wishes-list',JSON.stringify(list));}
function render(){
 document.querySelector('#list-title').textContent=`Хотелки ${list.name}`;
 document.querySelector('#list-subtitle').textContent=[list.occasion,list.date,guest?'список друга':''].filter(Boolean).join(' · ');
 wishForm.hidden=guest;
 shareResult.textContent=guest?'Это снимок списка. Чтобы уточнить подарок, свяжись с владельцем.':'';
 wishesEl.replaceChildren();
 if(!list.wishes.length){const p=document.createElement('p');p.className='local-note';p.textContent='Пока здесь пусто ✨';wishesEl.append(p);}
 list.wishes.forEach((wish,index)=>{
  const row=document.createElement('div');row.className='wish-item';
  let link;try{const u=new URL(wish.link);if(['http:','https:'].includes(u.protocol))link=u.href}catch{}
  const name=document.createElement(link?'a':'span');name.textContent=wish.name;
  if(link){name.href=link;name.target='_blank';name.rel='noopener noreferrer';}
  row.append(name);
  if(!guest){const remove=document.createElement('button');remove.type='button';remove.setAttribute('aria-label','Удалить желание');remove.textContent='×';remove.onclick=()=>{list.wishes.splice(index,1);save();render()};row.append(remove)}
  wishesEl.append(row);
 });
}
createForm.addEventListener('submit',e=>{e.preventDefault();const data=new FormData(createForm);list={name:data.get('name').trim(),occasion:data.get('occasion'),date:data.get('date'),wishes:[]};if(!list.name)return;guest=false;example=false;save();render();dialog.showModal()});
wishForm.addEventListener('submit',e=>{e.preventDefault();const data=new FormData(wishForm);const name=data.get('wish').trim();if(!name)return;list.wishes.push({name,link:data.get('link').trim()});save();wishForm.reset();render()});
document.querySelector('.close').onclick=()=>dialog.close();
document.querySelector('#example').onclick=()=>{guest=false;example=true;list={name:'Айгерим',occasion:'День рождения',date:'14 марта',wishes:[{name:'Наушники',link:''},{name:'Ручная кофемолка',link:''},{name:'Ароматная свеча',link:''}]};render();dialog.showModal()};
function encode(data){return btoa(String.fromCharCode(...new TextEncoder().encode(JSON.stringify(data)))).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'')}
function decode(value){const bytes=Uint8Array.from(atob(value.replace(/-/g,'+').replace(/_/g,'/')),c=>c.charCodeAt(0));const data=JSON.parse(new TextDecoder().decode(bytes));if(!data||typeof data.name!=='string'||!Array.isArray(data.wishes)||data.wishes.length>200)throw Error('invalid');return {name:data.name.slice(0,50),occasion:String(data.occasion||'').slice(0,50),date:String(data.date||'').slice(0,50),wishes:data.wishes.filter(w=>w&&typeof w.name==='string').map(w=>({name:w.name.slice(0,120),link:typeof w.link==='string'?w.link.slice(0,2048):''}))}}
shareButton.onclick=async()=>{const url=new URL(location.href);url.hash='list='+encode(list);try{await navigator.clipboard.writeText(url.href);shareResult.textContent='Ссылка скопирована. Отправь её друзьям.'}catch{shareResult.replaceChildren();const label=document.createElement('span');label.textContent='Скопируй ссылку: ';const input=document.createElement('input');input.value=url.href;input.readOnly=true;input.onclick=()=>input.select();shareResult.append(label,input);input.select()}};
const saved=localStorage.getItem('wishes-list');if(saved){try{const stored=JSON.parse(saved);const link=document.createElement('button');link.type='button';link.className='plain-link';link.textContent='Открыть мой список ↗';link.onclick=()=>{list=stored;guest=false;example=false;render();dialog.showModal()};document.querySelector('.create-footer').prepend(link)}catch{}}
if(location.hash.startsWith('#list=')){try{list=decode(location.hash.slice(6));guest=true;render();dialog.showModal()}catch{console.warn('Некорректная ссылка на список')}}
