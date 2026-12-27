// test only: serves the phone app on this PC with made-up answers, to look at it without the TV.
// usage: mock.mjs [answers.json: real titles instead of made-up ones]. PAGE_DIR: another folder with the page
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import {fileURLToPath} from 'node:url'
const D=process.env.PAGE_DIR||path.join(path.dirname(fileURLToPath(import.meta.url)),'../../tv-app/core/src/phone_app'), T={html:'text/html; charset=utf-8',js:'text/javascript',css:'text/css',png:'image/png'}
const F=process.argv[2]?JSON.parse(fs.readFileSync(process.argv[2],'utf8')):{}, slow=ms=>new Promise(r=>setTimeout(r,ms))
const mk=(k,n,l)=>Array.from({length:n},(_,i)=>({kind:k,id:i+1,title:['Big Buck Bunny','Sintel','Tears of Steel','Elephants Dream','Cosmos Laundromat'][i%5]+(i>4?' '+i:''),year:2008+i,poster:null,backdrop:null,genres:l?['Animation']:['Drama'],originalLanguage:l||'en',progress:i==1?.4:0}))
const show=F.show||{kind:'show',id:2,title:'Sintel',year:2010,runtime:15,rating:7.5,genres:['Animation','Fantasy'],overview:'A lonely young woman, Sintel, helps and befriends a dragon, whom she calls Scales. But when he is kidnapped by an adult dragon, Sintel decides to embark on a dangerous quest to find her lost friend.',seasons:[{number:1},{number:2}],more:mk('movie',6)}
const movie=F.movie||{...show,kind:'movie',seasons:undefined}, art=(F.movie||{}).backdrop||''
const eps=()=>(F.season||{episodes:Array.from({length:120},(_,i)=>({season:1,episode:i+1,title:'The Search '+(i+1),overview:'She sets out to look for her friend through snow and sand.'}))}).episodes
const keep=()=>F.movie?[{...F.movie,progress:.45},{kind:'episode',show:F.show.id,showTitle:F.show.title,season:1,episode:54,still:eps()[53].still,backdrop:F.show.backdrop,poster:F.show.poster,progress:.2}]:mk('movie',2).map((m,i)=>i===1&&state.keepat?{...m,progress:state.keepat}:m)
let state={typing:null,subDelay:0,subSize:100,setup:false,playing:true,state:'playing',title:movie.title,sub:String(movie.year),art,position:2130,duration:8880,paused:false,volume:40,muted:true,audio:[{id:1,lang:'eng',selected:true},{id:2,lang:'jpn'}],subs:[{id:1,lang:'nld'},{id:2,lang:'eng',selected:true},{id:3,lang:'eng',forced:true}],next:true}
let adds=(F.addons||[{name:'Example add-on',resources:['stream']}]).map((a,i)=>({id:i+1,version:'0.0.15',enabled:true,...a,lastError:null})), listed=true, fail=''
const play=a=>{state.playing=false;state.finding=true;setTimeout(()=>{Object.assign(state,{playing:true,finding:false,paused:false,state:'playing',position:0,title:a.from?.title||'?',sub:a.target.season?`S${a.target.season} · E${a.target.episode}`:'',art:a.from?.backdrop||''})},2500)}
setInterval(()=>{if(state.playing&&!state.paused)state.position++},1000)
const sub=(lang,mine,n,x={})=>({lang,mine,items:Array.from({length:n},(_,i)=>({key:lang+i,lang,title:'Release.'+i,provider:['OpenSubtitles v3','OpenSubtitles.org','OpenSubtitles'][i%3],fit:i===0,made:i%4?'GRP'+i:null,hi:i===2,translated:i===5,downloads:i%3===2?12840-i*900:null,...x}))})
const calls={
 'home.row':async a=>{await slow(+process.env.SLOW||150);return a.id==='continue'?keep():a.id==='upnext'?keep().slice(1):(a.page||1)>5?[]:F['row_'+a.id]||(a.id.startsWith('anime')?mk('show',8,'ja'):a.id.startsWith('library')?(F['row_popular-movie']||mk('movie',9)).slice(3,9):mk(a.id.endsWith('tv')?'show':'movie',10))},
 'library.list':()=>({items:listed?(F['row_anime-tv']||mk('show',3)).slice(2,6):[]}),
 'tmdb.search':async a=>{await slow(200);return /^zz/.test(a.query)?[]:F.search||[...mk('show',6),...mk('movie',6)]},'tmdb.suggest':()=>['Bleach','Bleak House','Blended','Bleeding Heart'],
 'tmdb.details':async a=>{await slow(350);return a.kind==='movie'?{...movie,position:2130,duration:8880}:{...show,next:{season:1,episode:54},started:true,nextAir:{season:2,episode:51,airDate:'2027-01-09'}}},
 'tmdb.season':async a=>{await slow(250);return{episodes:eps().map((e,i)=>({...e,season:a.season,watched:i<53,progress:i===53?.2:0,airDate:i>118?'2027-02-01':e.airDate}))}},
 'subs':async()=>{await slow(900);return{groups:[sub('en',true,14),sub('nl',true,5),...['de','fr','es','pt-BR','it','ja','ar','tr','pl','el','sr'].map((l,i)=>sub(l,false,1+i%4)),{lang:'',mine:false,items:[{key:'u',lang:'',provider:'Example add-on'}]}]}},
 'library.state':()=>({inLibrary:false}),'library.set':()=>({}),'library.status':()=>({files:12,matched:11}),'library.scan':async()=>{await slow(1200);return{}},
 'setup.accounts':()=>({debrids:[{id:'realdebrid',set:true},{id:'torbox',set:false}],tmdb:{set:true},opensubtitles:{set:false},trakt:{set:false}}),
 'addons.list':()=>adds,'addons.add':async a=>{await slow(700);if(!/^(https?|stremio):/.test(a.url))throw Error('That\'s not a link to an add-on');const x={id:Date.now(),name:'Comet',version:'2.1',enabled:true,resources:['stream']};adds.push(x);return x},'addons.remove':a=>{adds=adds.filter(x=>x.id!==a.id);return{}},'addons.enable':a=>{adds.find(x=>x.id===a.id).enabled=a.on;return{}},'addons.test':async()=>{await slow(900);return{ok:true,streams:42,ms:830}},
 'streams.list':async a=>{await slow(700);const s=(n,resolution,sz,codec,source,addon,languages,x={})=>({n,resolution,size:sz,codec,source,addon,languages,filename:`${a.kind==='movie'?'Film.2010':'Show.S01E54'}.${resolution}p.${source}.${codec}-GRP${n}.mkv`,...x});return{list:'x',addons:[{name:'Torrentio RD',state:'ok'},{name:'Slow add-on',state:'error'}],streams:[s(0,2160,21e9,'HEVC','WEB-DL','Torrentio RD',['en']),s(1,1080,2.1e9,'H.264','BluRay','Real-Debrid',['en'],{cached:true}),s(2,1080,8.4e9,'H.264','WEB-DL','Torrentio RD',['en','ja','fr','de','es'],{cached:true}),s(3,720,900e6,'H.264','WEBRip','MediaFusion',['ja']),s(4,1080,1.2e9,'HEVC','WEB-DL','Torrentio RD',['en'])]}}
}
http.createServer((q,s)=>{let b='';q.on('data',d=>b+=d);q.on('end',async()=>{
 if(q.method==='GET'){const f=q.url==='/'?'index.html':q.url.slice(1);if(f==='manifest.webmanifest'){s.writeHead(200,{'content-type':'application/manifest+json'});return s.end('{"name":"TV Box"}')}if(!/^(index\.html|app\.js|app\.css|icon\.png)$/.test(f)){s.writeHead(404);return s.end()}s.writeHead(200,{'content-type':T[f.split('.').pop()],'content-security-policy':"default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https://image.tmdb.org; connect-src 'self'; manifest-src 'self'; base-uri 'none'; form-action 'none'"});return s.end(fs.readFileSync(path.join(D,f)))}
 const a=JSON.parse(b||'{}');let c=200,r={};
 if(q.url==='/api/pair'){if(!a.code)r={shown:true};else if(a.code==='1234')r={key:'k'};else{c=403;r={error:"That's not the code on the TV."}}}
 else if(!q.headers['x-tv-key']){c=401;r={error:'pair'}}
 else if(fail==='all'&&q.url!=='/api/set')return s.destroy()
 else if(q.url==='/api/state')r=state
 // test: what the tv is doing, set from outside
 else if(q.url==='/api/set'){Object.assign(state,a);if(a.listed!==undefined)listed=a.listed;fail=a.fail??fail}
 else if(q.url==='/api/do'){console.log(b);const st=state;if(a.act==='toggle')st.paused=!st.paused;if(a.act==='mute')st.muted=a.on;if(a.act==='volume'){st.volume=a.v;st.muted=false}if(a.act==='stop')st.playing=false;if(a.act==='seek')st.position=Math.max(0,st.position+a.by);if(a.act==='seekTo')st.position=a.to;if(a.act==='type'&&st.typing&&a.id===st.typing.id){if(a.text!==undefined)st.typing.text=a.text;if(a.enter)st.typing=null}if(a.act==='subDelay')st.subDelay=a.v;if(a.act==='subSize')st.subSize=a.v;if(a.act==='sub')st.subs.forEach(t=>t.selected=t.id===a.id);if(a.act==='audio')st.audio.forEach(t=>t.selected=t.id===a.id)
  if(a.act==='subPick')setTimeout(()=>{st.subs.forEach(t=>t.selected=false);st.subs=[...st.subs,{id:st.subs.length+1,lang:a.lang,external:true,selected:true,title:'Release'}]},1500)
  if(a.act==='play'){await slow(900);if(a.target.tmdb===99){r={ok:false,why:'nosources',sources:0}}else{play(a);r={ok:true}}}else r={ok:true}}
 else if(fail&&a.method.startsWith(fail)){c=400;r={error:'The TV box is offline'}}
 else try{r=await calls[a.method]?.(a.args)??{}}catch(e){c=400;r={error:e.message}}
 s.writeHead(c,{'content-type':'application/json'});s.end(JSON.stringify(r))})}).listen(+process.env.PORT||8123,'127.0.0.1',()=>console.log('up'))
