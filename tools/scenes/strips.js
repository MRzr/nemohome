const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:390,height:172},deviceScaleFactor:3});
for(const e of ['zatoka','utes','jezirko','jezero'])for(const t of ['rano','den','zapad','noc']){await p.goto(`file:///tmp/nd/exp/strip-${e}-${t}.html`);await p.screenshot({path:`out/strip-${e}-${t}.png`})}await b.close()})()
