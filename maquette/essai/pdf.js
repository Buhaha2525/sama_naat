const {chromium}=require(require('child_process').execSync('npm root -g').toString().trim()+'/playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage();await p.goto('file:///tmp/essai/fiche.html',{waitUntil:'networkidle'});await p.pdf({path:'/tmp/essai/fiche.pdf',preferCSSPageSize:true,printBackground:true});await b.close()})();
