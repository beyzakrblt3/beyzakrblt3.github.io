const toggle=document.querySelector('.menu-toggle');const menu=document.querySelector('#navigation');
function closeMenu(){menu?.classList.remove('is-open');toggle?.setAttribute('aria-expanded','false');}
toggle?.addEventListener('click',()=>{const open=menu.classList.toggle('is-open');toggle.setAttribute('aria-expanded',String(open));});
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&menu?.classList.contains('is-open')){closeMenu();toggle.focus();}});
menu?.addEventListener('click',e=>{if(e.target.closest('a'))closeMenu();});
const mq=window.matchMedia('(min-width:1191px)');mq.addEventListener('change',closeMenu);
const year=document.querySelector('#year');if(year)year.textContent=new Date().getFullYear();
async function loadProfile(){try{const response=await fetch('data/profile.json');if(!response.ok)throw Error('HTTP '+response.status);const profile=JSON.parse((await response.text()).replace(/^\uFEFF/,''));for(const node of document.querySelectorAll('[data-profile]')){const key=node.dataset.profile;const value=key==='aiLabName'?profile.settings?.aiLabName:profile[key];if(typeof value==='string'&&value.trim())node.textContent=value;}}catch(error){console.warn('Profil verisi yüklenemedi:',error);}}
loadProfile();
const filters=document.querySelectorAll('[data-filter]');const timeline=document.querySelectorAll('[data-category]');filters.forEach(button=>button.addEventListener('click',()=>{const category=button.dataset.filter;filters.forEach(b=>b.setAttribute('aria-pressed',String(b===button)));let count=0;timeline.forEach(item=>{item.hidden=category!=='Tümü'&&item.dataset.category!==category;if(!item.hidden)count++;});const status=document.querySelector('#filter-status');if(status)status.textContent=count+' deneyim gösteriliyor.';}));
