// test only: drives the phone app in a headless Chrome at phone size. usage: look.mjs <base url> <out dir> [key]
import {spawn} from 'node:child_process'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'
const [base,out,key]=process.argv.slice(2); fs.mkdirSync(out,{recursive:true}); const prof=fs.mkdtempSync(path.join(os.tmpdir(),'look-'))
const ch=spawn('C:/Program Files/Google/Chrome/Application/chrome.exe',['--headless=new','--remote-debugging-port='+(process.env.CDP||9343)+'','--user-data-dir='+prof,'--no-first-run','--mute-audio','about:blank'],{stdio:'ignore'})
const wait=ms=>new Promise(r=>setTimeout(r,ms)); let t; for(let i=0;i<40&&!t;i++){await wait(250);try{t=(await (await fetch(`http://127.0.0.1:${process.env.CDP||9343}/json`)).json()).find(x=>x.type==='page')}catch{}}
const ws=new WebSocket(t.webSocketDebuggerUrl); await new Promise(r=>ws.onopen=r); let n=0;const p={};const errs=[]
ws.onmessage=m=>{const d=JSON.parse(m.data);if(d.id)p[d.id](d);else if(d.method==='Runtime.exceptionThrown')errs.push(d.params.exceptionDetails.exception?.description||d.params.exceptionDetails.text);else if(d.method==='Log.entryAdded'&&d.params.entry.level==='error')errs.push(d.params.entry.text+' '+(d.params.entry.url||''))}
const cdp=(method,params={})=>new Promise(r=>{p[++n]=r;ws.send(JSON.stringify({id:n,method,params}))})
export const js=async e=>(await cdp('Runtime.evaluate',{expression:e,awaitPromise:true,returnByValue:true})).result?.result?.value
const shot=async f=>fs.writeFileSync(path.join(out,f+'.png'),Buffer.from((await cdp('Page.captureScreenshot',{format:'png'})).result.data,'base64'))
await cdp('Runtime.enable');await cdp('Log.enable');await cdp('Page.enable');await cdp('Emulation.setFocusEmulationEnabled',{enabled:true});await cdp('Emulation.setDeviceMetricsOverride',{width:+process.env.W||390,height:+process.env.H||844,deviceScaleFactor:1.5,mobile:true})
const tap=async s=>{const ok=await js(`(()=>{const e=[...document.querySelectorAll('button')].find(b=>b.getClientRects().length&&(b.getAttribute('aria-label')===${JSON.stringify(s)}||b.textContent.trim()===${JSON.stringify(s)}));if(!e)return false;e.click();return true})()`);if(!ok)errs.push('no button: '+s);await wait(600)}
const over=()=>js(`document.documentElement.scrollWidth>innerWidth?'WIDER THAN SCREEN '+document.documentElement.scrollWidth:''`)
const steps=JSON.parse(fs.readFileSync(0,'utf8')); await cdp('Page.navigate',{url:base}); await wait(900)
if(key){await js(`localStorage.setItem('tvkey',${JSON.stringify(key)})`);await cdp('Page.reload');await wait(1500)}
const ptr=(type,x,y)=>cdp('Input.dispatchTouchEvent',{type,touchPoints:type==='touchEnd'?[]:[{x,y}]})
for(const s of steps){if(s.drag){const[x,y,x2,y2]=s.drag;await ptr('touchStart',x,y);for(let i=1;i<=6;i++){await ptr('touchMove',x+(x2-x)*i/6,y+(y2-y)*i/6);await wait(16)}await ptr('touchEnd');await wait(450)}if(s.type)await cdp('Input.insertText',{text:s.type});if(s.tap)await tap(s.tap);if(s.js)console.log('js:',await js(s.js));if(s.set)await js(`fetch('/api/set',{method:'POST',headers:{'x-tv-key':'k'},body:JSON.stringify(${JSON.stringify(s.set)})}).then(()=>1)`);if(s.wait)await wait(s.wait);if(s.shot){await shot(s.shot);const o=await over();if(o)errs.push(s.shot+': '+o)}}
console.log(errs.length?'PROBLEMS:\n'+errs.join('\n'):'no page errors'); ws.close(); ch.kill(); await wait(400); try{fs.rmSync(prof,{recursive:true,force:true})}catch{}; process.exit(0)
