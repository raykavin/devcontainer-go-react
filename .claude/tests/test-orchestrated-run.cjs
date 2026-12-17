// Offline tests of the saved workflow. No credentials or paid calls.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
const source = fs.readFileSync(path.join(__dirname, '../workflows/orchestrated-run.js'), 'utf8');
const body = source.replace(/^export const meta = \{[\s\S]*?^\}\s*/m, '');
const execute = new AsyncFunction('args', 'agent', 'parallel', body);
const fullstack = fs.existsSync(path.join(__dirname, '../agents/react-implementer.md'));
const base = 'a'.repeat(40);
const file = fullstack ? 'backend/internal/a.go' : 'internal/a.go';
const other = fullstack ? 'frontend/src/B.tsx' : 'internal/b.go';
const task = (id, role, file) => ({id, role, task:'Implement owned file', paths:[file]});
async function run(input, fail, throws) {
  const calls = [];
  let active=0, peak=0;
  const result = await execute(input, async (_prompt, opts) => {
    calls.push(opts);
    active++; peak=Math.max(peak,active);
    await Promise.resolve();
    active--;
    if(opts.label===fail) {
      if(throws) throw Error('simulated provider failure');
      return null;
    }
    return 'Evidence from '+opts.label;
  }, async thunks => Promise.all(thunks.map(fn=>fn())));
  return {result,calls,peak};
}
(async () => {
  const review = {mode:'review',scope:'current diff',security:true,...(fullstack?{ui:true}:{})};
  const r=await run(review);
  assert.equal(r.result.status,'results-received');
  assert.equal(r.peak,fullstack?3:2);
  assert.equal(r.calls.at(-1).label,'reconcile');
  assert.equal(r.calls[1].model,'opus');
  assert.equal(r.result.validated,false);
  for(const throws of [false,true]){
    const partial=await run(review,'security',throws);
    assert.equal(partial.result.status,'incomplete');
    assert.equal(partial.result.results[1].status,'missing');
    const noSummary=await run(review,'reconcile',throws);
    assert.equal(noSummary.result.status,'incomplete');
  }
  const comparison=await run({mode:'compare',scope:'bug',hypotheses:['race','invalid input']});
  assert.equal(comparison.peak,2);
  assert.equal(comparison.calls.length,3);
  const workers={mode:'workers',scope:'feature',base,approved:true,tasks:[task('a','go',file),task('b',fullstack?'react':'go',other)]};
  const w=await run(workers);
  assert.equal(w.peak,2);
  assert.equal(w.calls.length,2);
  assert(w.calls.every(x=>x.isolation==='worktree'));
  assert.equal(w.result.validated,false);
  const failed=await run(workers,'b',true);
  assert.equal(failed.result.status,'incomplete');
  for (const bad of [undefined,{...workers,approved:false},{...workers,base:'main'},{...workers,tasks:[task('a','go',file),task('b','go',file)]},{...workers,tasks:[task('a','go','../secret')]},{...workers,tasks:[task('a','go','.env')]},{...workers,tasks:[...workers.tasks,task('c','go',file)]},{mode:'compare',scope:'bug',hypotheses:['same','same']}]) {
    const b=await run(bad);
    assert.equal(b.result.status,'invalid-input');
    assert.equal(b.calls.length,0);
  }
  console.log('Orchestration workflow tests passed (offline mock).');
})().catch(err=>{console.error(err);process.exitCode=1});
