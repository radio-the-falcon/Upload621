import{t as e}from"./jquery.module-DShSibMs.js";import{n as t,t as n}from"./ModuleRegistry-DzsZYyGb.js";import{t as r}from"./Logger-DDGrRjf9.js";e(()=>{let e=t;e.mark(`end`);let i=[`Loaded`,`
 ⤷ in ${e.measurePretty(`start`,`end`)}`];if(n.list.length){i.push(`
 ⤷ with ${n.list.length} module${n.list.length>1?`s`:``}`);for(let t of n.list)i.push(`
   - ${t}: ${e.measurePretty(`start`,`module-${t}`)}`)}n.exportCount&&i.push(`
 ⤷ with ${n.exportCount} export${n.exportCount>1?`s`:``}`),r.log(...i),e.clear()});