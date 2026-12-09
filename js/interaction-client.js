import {createClient} from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.89.0/+esm';
import {config} from './interaction-config.js';
export const db=createClient(config.url,config.key);
export function unwrap(r){if(r.error)throw r.error;return r.data;}
export function el(tag,text,cls){const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e;}
export function btn(label,fn){const b=el('button',label);b.type='button';b.onclick=async()=>{b.disabled=true;try{await fn();}catch(e){alert(e.message||String(e));}finally{b.disabled=false;}};return b;}
export async function session(){return unwrap(await db.auth.getSession()).session;}
export async function captcha(container){if(!window.turnstile){await new Promise((resolve,reject)=>{const s=document.createElement('script');s.src='https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';s.onload=resolve;s.onerror=reject;document.head.append(s);});}return new Promise((resolve,reject)=>{container.replaceChildren();window.turnstile.render(container,{sitekey:config.siteKey,callback:resolve,'error-callback':()=>reject(new Error('CAPTCHA doğrulanamadı. Sayfayı yenileyip tekrar deneyin.')),'expired-callback':()=>reject(new Error('Doğrulama süresi doldu.'))});});}
