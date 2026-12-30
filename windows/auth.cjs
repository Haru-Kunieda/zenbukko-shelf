'use strict';
const path=require('node:path'), fs=require('node:fs'), {pathToFileURL}=require('node:url');
const BACK=path.join(__dirname,'backend'), DATA=path.join(__dirname,'data');
const sessionPath=path.join(DATA,'session.json');
const home='https://www.nnn.ed.nico/my_course?tab=zen_univ';
let browser=null,page=null,phase='idle',message='';
async function start(){
 if(phase==='opening'||phase==='checking')return;
 if(browser&&browser.connected){phase='waiting';message='専用のZEN Study画面でログインしてください。';await page?.bringToFront().catch(()=>{});return}
 phase='opening';message='ログイン画面を開いています。';
 try{
 const {resolveBrowserExecutablePath}=await import(pathToFileURL(path.join(BACK,'dist/services/browser.js')).href);
 const pu=require(path.join(BACK,'node_modules','puppeteer'));const puppeteer=pu.default||pu;
 browser=await puppeteer.launch({headless:false,executablePath:await resolveBrowserExecutablePath(),defaultViewport:null,userDataDir:path.join(DATA,'auth-profile'),args:['--window-size=1280,900']});
 browser.once('disconnected',()=>{browser=null;page=null;if(phase!=='verified'){phase='closed';message='ログイン画面が閉じられました。もう一度開いてください。'}});
 page=(await browser.pages())[0]||await browser.newPage();
 await page.goto(home,{waitUntil:'domcontentloaded',timeout:25000}).catch(()=>{});
 phase='waiting';message='専用ブラウザでログインしたら、ここで「ログインを確認」を押してください。';
 }catch(e){phase='error';message='ログイン画面を開けませんでした。ChromeまたはEdgeが起動できるか確認してください。';if(browser)await browser.close().catch(()=>{});browser=null;page=null}
}
async function verify(){
 if(!browser?.connected){phase='closed';message='先にログイン画面を開いてください。';return}
 if(phase==='checking')return;
 phase='checking';message='ZEN Studyの接続を確認しています。';
 let probe;
 try{
 probe=await browser.newPage();await probe.goto(home,{waitUntil:'domcontentloaded',timeout:30000});
 await probe.waitForFunction(()=>document.querySelector('a[href*="/courses/"],a[href*="my_course?tab="],a[href*="logout"],a[href*="sign_out"]')!==null,{timeout:10000}).catch(()=>{});
 const u=new URL(probe.url());
 const observed=await probe.evaluate(()=>({course:[...document.querySelectorAll('a[href*="/courses/"]')].map(a=>a.getAttribute('href')||'').map(h=>h.match(/\/courses\/(\d+)/)?.[1]).find(Boolean)||null,menu:!!document.querySelector('a[href*="my_course?tab="],a[href*="logout"],a[href*="sign_out"]')}));
 const validHost=u.hostname==='www.nnn.ed.nico'||u.hostname==='nnn.ed.nico';
 if(!validHost||!u.pathname.startsWith('/my_course')||(!observed.course&&!observed.menu)){phase='waiting';message='ログイン済みの科目画面を確認できませんでした。専用ブラウザでログインを完了してから再度確認してください。';return}
 const cookies=(await browser.defaultBrowserContext().cookies()).filter(c=>/(^|\.)nnn\.ed\.nico$/i.test(c.domain.replace(/^\./,''))).map(c=>({name:c.name,value:c.value,domain:c.domain,path:c.path,expires:c.expires,httpOnly:c.httpOnly,secure:c.secure,sameSite:c.sameSite}));
 if(!cookies.length)throw Error('No session');
 const session={savedAt:new Date().toISOString(),userAgent:await probe.evaluate(()=>navigator.userAgent),cookies};
 if(observed.course){const {NnnClient}=await import(pathToFileURL(path.join(BACK,'dist/services/nnnClient.js')).href);await new NnnClient(session).getCourseDetails(Number(observed.course))}
 const {SessionStore}=await import(pathToFileURL(path.join(BACK,'dist/session/sessionStore.js')).href);await new SessionStore(sessionPath).save(session);
 phase='verified';message='ログインを確認しました。科目を追加できます。';await browser.close().catch(()=>{});browser=null;page=null;
 }catch(e){phase='waiting';message='接続を確認できませんでした。ログインが完了しているか確認し、もう一度試してください。'}
 finally{if(probe&&!probe.isClosed())await probe.close().catch(()=>{});if(browser?.connected)await page?.bringToFront().catch(()=>{})}
}
function snapshot(){return {phase,message,hasSession:fs.existsSync(sessionPath)}}
module.exports={start,verify,snapshot};
