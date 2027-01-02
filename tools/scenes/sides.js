const {chromium}=require('playwright');const D=process.argv[2];(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1950,height:430},deviceScaleFactor:1.5});
for(const e of ['zatoka','jezero'])for(const t of ['rano','den','zapad']){await p.goto(`file://${D}/sides-${e}-${t}.html`);await p.screenshot({path:`${D}/sides-${e}-${t}.png`})}await b.close()})()
