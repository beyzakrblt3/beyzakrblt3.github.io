const toggle=document.querySelector('.menu-toggle');const menu=document.querySelector('#navigation');
function closeMenu(){menu?.classList.remove('is-open');toggle?.setAttribute('aria-expanded','false');}
toggle?.addEventListener('click',()=>{const open=menu.classList.toggle('is-open');toggle.setAttribute('aria-expanded',String(open));});
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&menu?.classList.contains('is-open')){closeMenu();toggle.focus();}});
menu?.addEventListener('click',e=>{if(e.target.closest('a'))closeMenu();});
const mq=window.matchMedia('(min-width:1191px)');mq.addEventListener('change',closeMenu);
const year=document.querySelector('#year');if(year)year.textContent=new Date().getFullYear();
const labels={github:'GitHub',linkedin:'LinkedIn',instagram:'Instagram','1000kitap':'1000Kitap',email:'E-posta'};
function safeLink(value,key){if(typeof value!=='string'||!value.trim())return null;try{const url=new URL(key==='email'&&!value.startsWith('mailto:')?'mailto:'+value:value);return key==='email'?(url.protocol==='mailto:'?url.href:null):(url.protocol==='https:'?url.href:null);}catch{return null;}}
async function loadProfile(){try{const response=await fetch('data/profile.json');if(!response.ok)throw Error('HTTP '+response.status);const profile=JSON.parse((await response.text()).replace(/^\uFEFF/,''));for(const node of document.querySelectorAll('[data-profile]')){const key=node.dataset.profile;const value=key==='aiLabName'?profile.settings?.aiLabName:profile[key];if(typeof value==='string'&&value.trim())node.textContent=value;}const social=document.querySelector('#social-links');if(social){social.replaceChildren();for(const [key,label] of Object.entries(labels)){const value=safeLink(profile.social?.[key],key);const node=document.createElement(value?'a':'span');node.textContent=label;if(value){node.href=value;if(key!=='email'){node.target='_blank';node.rel='noopener noreferrer';}}else{node.className='pending';node.title='Bağlantı henüz eklenmedi';}social.append(node);}}}catch(error){console.warn('Profil verisi yüklenemedi:',error);}}
loadProfile();
