// CSV/TSV (quoted fields, escaped quotes); one record per physical line.
export const norm=s=>String(s??'').trim().normalize('NFC').toLocaleLowerCase('tr-TR');
const reading=new Map([['','unknown'],['okudum','completed'],['okuyorum','reading'],['okuyacağım','planned'],['okumadım','unread'],['henüz okumadım','unread'],['yarım bıraktım','abandoned'],...['unknown','completed','reading','planned','unread','abandoned'].map(x=>[x,x])]);
const ownership=new Map([['',null],['evet',true],['hayır',false],['true',true],['false',false],['belirtilmedi',null]]);
export function splitRow(line){
 let delimiters={'\t':0,';':0,',':0},quoted=false;
 for(let i=0;i<line.length;i++){const c=line[i];if(c==='"'){if(quoted&&line[i+1]==='"'){i++;continue;}quoted=!quoted;}else if(!quoted&&c in delimiters)delimiters[c]++;}
 const sep=delimiters['\t']?'\t':delimiters[';']?';':',';
 let cell='',out=[];quoted=false;
 for(let i=0;i<line.length;i++){const c=line[i];if(c==='"'){if(quoted&&line[i+1]==='"'){cell+='"';i++;}else quoted=!quoted;}else if(c===sep&&!quoted){out.push(cell.trim());cell='';}else cell+=c;}
 if(quoted)throw Error('Kapanmamış tırnak');out.push(cell.trim());return out;
}
export const bookKey=(title,author)=>norm(title)+'\u0000'+norm(author);
export function planImport(text,books){
 const seen=new Set(books.map(b=>bookKey(b.contents.title,b.author))), result=[];const lines=text.replace(/^\uFEFF/,'').split(/\r?\n/);if(lines.filter(x=>x.trim()).length>200)throw Error('Bir aktarımda en fazla 200 dolu satır.');
 for(const [i,line] of lines.entries()){if(!line.trim())continue;try{
  let [title,author,own='',read='',...rest]=splitRow(line);if(i===0&&['kitap adı','title'].includes(norm(title))&&['yazar','author'].includes(norm(author)))continue;
  if(!title||!author||title.length>300||author.length>300||rest.length)throw Error('Kitap adı ve yazar gerekli; en fazla dört alan.');
  if(!read&&!ownership.has(norm(own))&&reading.has(norm(own))){read=own;own='';}
  if(!ownership.has(norm(own))||!reading.has(norm(read)))throw Error('Sahiplik veya okuma durumu geçersiz.');
  const key=bookKey(title,author);if(seen.has(key)){result.push({line:i+1,title,status:'duplicate'});continue;}seen.add(key);
  result.push({line:i+1,title,status:'ready',data:{title,author,owned:ownership.get(norm(own)),reading_status:reading.get(norm(read)),is_published:false}});
 }catch(e){result.push({line:i+1,title:line.slice(0,100),status:'error',error:e.message});}}
 return result;
}
