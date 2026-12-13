(function(){
var tz=__TZ__,lang=__LANG__,L=__LABELS__;
function iso(d){return new Intl.DateTimeFormat('en-CA',{timeZone:tz,year:'numeric',month:'2-digit',day:'2-digit'}).format(d);}
var now=new Date(),t=iso(now),rows=document.querySelectorAll('tr[data-d]'),row=null,i;
for(i=0;i<rows.length;i++){if(rows[i].getAttribute('data-d')===t){row=rows[i];break;}}
if(!row)return;
var m=document.querySelector('tr.today');if(m&&m!==row)m.classList.remove('today');
row.classList.add('today');
var cs=row.querySelectorAll('td[data-k]');
for(i=0;i<cs.length;i++){var k=cs[i].getAttribute('data-k'),tg=document.querySelector('#today-card td[data-k="'+k+'"]');if(tg)tg.textContent=cs[i].textContent.trim();}
var dg=document.getElementById('d-g');
if(dg){var dt=new Date(row.getAttribute('data-d')+'T12:00:00Z');dg.textContent=new Intl.DateTimeFormat(lang==='ar'?'ar-EG-u-nu-latn':'en-GB',{timeZone:'UTC',day:'numeric',month:'long',year:'numeric'}).format(dt);}
var dh=document.getElementById('d-h');if(dh&&row.getAttribute('data-h'))dh.textContent=row.getAttribute('data-h')+(lang==='ar'?' هـ':'');
var hm=new Intl.DateTimeFormat('en-GB',{timeZone:tz,hour:'2-digit',minute:'2-digit',hour12:false}).format(now),
mn=parseInt(hm.slice(0,2),10)*60+parseInt(hm.slice(3,5),10),nx=null,keys=Object.keys(L);
for(i=0;i<keys.length;i++){var c=row.querySelector('td[data-k="'+keys[i]+'"]');if(!c)continue;var s=c.textContent.trim(),v=parseInt(s.slice(0,2),10)*60+parseInt(s.slice(3,5),10);if(v>mn){nx={k:keys[i],v:v};break;}}
var out=document.getElementById('next');if(!out)return;
if(!nx){out.textContent=lang==='ar'?'انتهت مواقيت اليوم، والفجر بعد منتصف الليل.':"Today's times have passed; Fajr comes after midnight.";return;}
var d=nx.v-mn,h=Math.floor(d/60),mm=d%60,txt=h?(lang==='ar'?h+' ساعة و'+mm+' دقيقة':h+'h '+mm+'m'):(lang==='ar'?mm+' دقيقة':mm+'m');
out.textContent=(lang==='ar'?'الصلاة القادمة: ':'Next prayer: ')+L[nx.k]+(lang==='ar'?' بعد ':' in ')+txt;
})();
