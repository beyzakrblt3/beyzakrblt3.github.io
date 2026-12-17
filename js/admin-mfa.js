import {db,unwrap,el,btn} from './interaction-client.js';
// Admin permissions remain server-side. This screen only completes MFA.
export async function ensureAdminMfa(root,status,rerender){
 const aal=unwrap(await db.auth.mfa.getAuthenticatorAssuranceLevel());
 const admin=unwrap(await db.rpc('check_admin'))===true;
 if(aal.currentLevel==='aal2'){
  if(!admin)status.textContent='Bu oturum yönetici değil.';
  return admin;
 }
 const factors=unwrap(await db.auth.mfa.listFactors());
 const verified=factors.totp.filter(f=>f.status==='verified');
 if(!admin&&!verified.length){status.textContent='Bu oturum yönetici değil veya MFA kurulumu gerekiyor. Çıkış yap.';return false;}
 status.textContent='Yönetici işlemleri için doğrulama kodu gerekli.';
 const area=el('section');root.append(area);
 function codeForm(id){
  const input=el('input');input.type='text';input.inputMode='numeric';input.autocomplete='one-time-code';input.maxLength=6;input.placeholder='6 haneli kod';input.setAttribute('aria-label','Authenticator kodu');
  area.append(input,btn('Kodu doğrula',async()=>{
   if(!/^\d{6}$/.test(input.value.trim()))throw Error('6 haneli kod gir.');
   unwrap(await db.auth.mfa.challengeAndVerify({factorId:id,code:input.value.trim()}));input.value='';await rerender();
  }));
 }
 if(verified.length){
  const select=el('select');select.setAttribute('aria-label','Doğrulama yöntemi');
  for(const f of verified){const o=el('option',f.friendly_name||'Authenticator');o.value=f.id;select.append(o);}
  area.append(select,btn('Doğrulamaya devam et',async()=>{const id=select.value;area.replaceChildren();codeForm(id);}));return false;
 }
 area.append(el('p','Telefonundaki Authenticator uygulamasını hazırla. QR kodunu veya kurulum anahtarını kimseyle paylaşma.'),btn('Authenticator kur',async()=>{
  const factor=unwrap(await db.auth.mfa.enroll({factorType:'totp',friendlyName:'BK Admin '+Date.now()}));
  area.replaceChildren();const img=el('img');
  // Supabase returns a data:image/svg+xml QR code. Never inject it as HTML.
  if(typeof factor.totp.qr_code==='string'&&factor.totp.qr_code.startsWith('data:image/svg+xml')){img.src=factor.totp.qr_code;img.alt='Authenticator kurulum QR kodu';img.width=220;area.append(img);}
  const secret=el('code',factor.totp.secret);area.append(el('p','QR okunmazsa uygulamada zaman tabanlı hesap ekle ve şu anahtarı kullan:'),secret);
  codeForm(factor.id);
  area.append(btn('Kurulumu iptal et',async()=>{unwrap(await db.auth.mfa.unenroll({factorId:factor.id}));await rerender();}));
 }));return false;
}
