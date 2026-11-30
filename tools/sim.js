#!/usr/bin/env node
/*
 * PMD TTRPG playtest CLI.
 * Runs the exact engine embedded in tools/pmd-playtest-arena.html (single source of truth).
 *
 *   node tools/sim.js --class mage --level 5 --difficulty medium --encounters 50
 *   node tools/sim.js --all --level 5 --md reports/balance-L5.md
 *   node tools/sim.js --team warrior,mage,cleric,rogue --mode crawl --ed-rule rulebook
 *
 * Options:
 *   --class <id>          one class, party of 4 (default: mage)
 *   --team a,b,c,d        mixed party of four
 *   --all                 run every class (Full Guild Gauntlet)
 *   --level <1-20>        default 5
 *   --difficulty <easy|medium|hard>   default medium
 *   --encounters <n>      default 50
 *   --seed <n>            default 1337
 *   --ed-rule <spec|rulebook>   --hp-rule <spec|5e>   --mode <fresh|crawl>
 *   --aggr <cautious|normal|reckless>   --reserve <0-90>  (ED % kept before converting)
 *   --ess-bonus           add class Essence Bonus from level tables
 *   --enemy-hp <pct>  --enemy-dmg <pct>  --food <pct>
 *   --md <file>           also write the Markdown balance report
 *   --summary             print only the summary table
 */
'use strict';
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const html = fs.readFileSync(path.join(__dirname, 'pmd-playtest-arena.html'), 'utf8');
const m = html.match(/<script id="pmd-engine">([\s\S]*?)<\/script>/);
if (!m) { console.error('Engine script not found in pmd-playtest-arena.html'); process.exit(1); }
const sandbox = { module: { exports: {} } };
vm.runInNewContext(m[1], sandbox);
const PMD = sandbox.module.exports;

function args(argv) {
  const o = {};
  for (let i = 2; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith('--')) continue;
    const k = a.slice(2);
    const nx = argv[i + 1];
    if (nx === undefined || nx.startsWith('--')) o[k] = true; else { o[k] = nx; i++; }
  }
  return o;
}
const A = args(process.argv);
if (A.help || A.h) { console.log(fs.readFileSync(__filename, 'utf8').split('\n').slice(2, 25).join('\n')); process.exit(0); }

const level = Math.min(20, Math.max(1, +(A.level || 5)));
const diff = A.difficulty || A.diff || 'medium';
if (!PMD.DUNGEONS[diff]) { console.error('difficulty must be easy | medium | hard'); process.exit(1); }
const n = +(A.encounters || A.n || 50);
const seed = +(A.seed || 1337);
const rules = {
  edRule: A['ed-rule'] || 'spec', hpRule: A['hp-rule'] || 'spec', runMode: A.mode || 'fresh', aggr: A.aggr || 'normal',
  reserve: (A.reserve != null ? +A.reserve : 25) / 100, essBonus: !!A['ess-bonus'],
  ehp: (A['enemy-hp'] != null ? +A['enemy-hp'] : 100) / 100, edmg: (A['enemy-dmg'] != null ? +A['enemy-dmg'] : 100) / 100,
  food: (A.food != null ? +A.food : 15) / 100
};

function checkClass(c) { if (!PMD.CLASSES[c]) { console.error('Unknown class "' + c + '". Options: ' + PMD.ORDER.join(', ')); process.exit(1); } return c; }

let teams, title;
if (A.all) { teams = PMD.ORDER.map(c => [c, c, c, c]); title = 'PMD Full Guild Gauntlet — All 18 Classes'; }
else if (A.team) { const t = String(A.team).split(',').map(s => checkClass(s.trim())); if (t.length !== 4) { console.error('--team needs 4 classes'); process.exit(1); } teams = [t]; title = 'PMD Balance Report — Dream Team'; }
else { const c = checkClass(A.class || 'mage'); teams = [[c, c, c, c]]; title = 'PMD Balance Report — ' + PMD.CLASSES[c].name + ' ×4'; }

const runs = teams.map(team => PMD.simulate({ team, level, diff, n, seed, rules }));
const list = [];
runs.forEach(r => Object.values(r.byClass).forEach(o => list.push(o)));

const pad = (s, w, right) => { s = String(s); return right ? s.padStart(w) : s.padEnd(w); };
const mark = { g: '✔', a: '~', b: '✘' };
console.log(`\n${title}\nL${level} · ${PMD.DUNGEONS[diff].name} · ${n} encounters · seed ${seed}\n${PMD.rulesLine(runs[0].rules)}\n`);
console.log(pad('Class', 13) + pad('Rank', 13) + ['Surv', 'Won', 'Rnds', 'PPleft', 'EDleft', 'Dry', 'Conv', 'Heals', 'Food', 'Hunger', 'Tgts'].map(h => pad(h, 7, true)).join(''));
list.forEach(o => {
  const g = o.grade.marks;
  console.log(pad(o.name, 13) + pad(o.grade.rank.replace(' in the Mystery Dungeon!', ''), 13) + [
    o.survivalPct.toFixed(0) + '%', o.victoryPct.toFixed(0) + '%', o.avgRounds.toFixed(1), o.ppLeft.toFixed(1), o.edLeft.toFixed(1),
    o.dryPct.toFixed(0) + '%', o.convPct.toFixed(0) + '%', o.healsPerFight.toFixed(1), o.foodPerFight.toFixed(1), o.hungerPct.toFixed(0) + '%',
    g.map(x => mark[x.g]).join('')
  ].map(v => pad(v, 7, true)).join(''));
});
if (!A.summary) {
  console.log('');
  list.forEach(o => { console.log(PMD.classBlock(o)); console.log(''); });
  console.log('KEY QUESTIONS');
  PMD.keyQuestions(list).forEach(q => console.log('- ' + q[0] + '\n    ' + q[1]));
}
if (A.md) {
  const out = path.resolve(String(A.md));
  fs.mkdirSync(path.dirname(out), { recursive: true });
  fs.writeFileSync(out, PMD.toMarkdown(runs, title));
  console.log('\nMarkdown report written to ' + out);
}
