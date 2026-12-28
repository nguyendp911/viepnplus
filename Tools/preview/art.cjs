// node Tools/preview/art.cjs OUT      needs esbuild, three and playwright
// Writes OUT/{portrait,step,wake}-KIND-N.png. Tools/preview/art.py crops them into the app.
const fs=require('fs'),http=require('http'),path=require('path'),{chromium}=require('playwright');
const out=process.argv[2],root=path.resolve(__dirname,'../..');
(async()=>{
  const js=require('esbuild').buildSync({entryPoints:[path.join(__dirname,'art.mjs')],bundle:true,format:'esm',write:false,nodePaths:(process.env.NODE_PATH||'').split(':')}).outputFiles[0].contents;
  const server=http.createServer((q,s)=>{
    if(q.url==='/')s.end('<!doctype html><script type="module" src="/art.js"></script>');
    else if(q.url==='/art.js'){s.setHeader('content-type','text/javascript');s.end(js);}
    else if(q.url.startsWith('/pets/'))s.end(fs.readFileSync(path.join(root,'App/Pets',path.basename(q.url))));
    else {s.statusCode=404;s.end();}
  }).listen(0);
  const browser=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
  await Promise.all([0,1,2].map(async kind=>{
    const page=await browser.newPage();page.on('pageerror',e=>{throw e;});
    await page.goto(`http://localhost:${server.address().port}/`);await page.waitForFunction('window.ready');await page.evaluate(k=>window.setup(k),kind);
    for(const [name,count] of [['portrait',6],['step',10],['wake',60]])for(let i=0;i<count;i++){
      const data=await page.evaluate(([n,i])=>window[n](i),[name,i]);
      fs.writeFileSync(path.join(out,`${name}-${kind}-${i}.png`),Buffer.from(data.split(',')[1],'base64'));
    }
  }));
  await browser.close();server.close();
})();
