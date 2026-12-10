// ARENA ZERO compressed game loader. Requires a modern browser with DecompressionStream.
(async()=>{try{
const names=['game.bundle.gz.b64.part0a','game.bundle.gz.b64.part0b','game.bundle.gz.b64.part0c','game.bundle.gz.b64.part0d','game.bundle.gz.b64.part1','game.bundle.gz.b64.part2','game.bundle.gz.b64.part3'];
const pieces=await Promise.all(names.map(async n=>{const r=await fetch('./'+n,{cache:'no-store'});if(!r.ok)throw new Error('Falha ao baixar '+n+': '+r.status);return r.text()}));
const encoded=pieces.join('').trim();
const binary=atob(encoded);
const bytes=Uint8Array.from(binary,c=>c.charCodeAt(0));
if(!('DecompressionStream'in window))throw new Error('Atualize o Chrome para executar este prototipo.');
const stream=new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
const source=await new Response(stream).text();
const url=URL.createObjectURL(new Blob([source],{type:'text/javascript'}));
try{await import(url)}finally{URL.revokeObjectURL(url)}
}catch(e){console.error(e);const s=document.getElementById('loading-screen');if(s){s.innerHTML='<b>NAO FOI POSSIVEL CARREGAR O JOGO</b><small>'+String(e.message||e)+'</small>'}}})();
