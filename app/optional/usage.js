// OPTIONAL: adds up your Claude Code token use from its local log files.
// Only used if you have Claude Code AND Node.js. Everyone else never sees this.
// Read-only. Nothing leaves your PC.
const fs = require('fs');
const path = require('path');
const os = require('os');

// Rough weights. Claude does not publish the exact limit formula, so this is an ESTIMATE.
const TYPE_WEIGHT = { input: 1, output: 5, cacheWrite: 1.25, cacheRead: 0.1 };
const MODEL_WEIGHT = (m) => /opus|fable/i.test(m) ? 5 : /haiku/i.test(m) ? 1 / 3 : 1; // Sonnet = 1

function walk(dir, out = []) {
  let entries = [];
  try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch { return out; }
  for (const e of entries) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, out);
    else if (e.name.endsWith('.jsonl')) out.push(p);
  }
  return out;
}

function niceProject(cwd, folder) {
  const s = (cwd || '').replace(/\\/g, '/');
  if (/scratch-workspaces/i.test(s) || /scratch-workspaces/i.test(folder)) return 'No folder (scratch sessions)';
  const parts = s.split('/').filter(Boolean);
  return parts[parts.length - 1] || folder || 'Other';
}

function claudeUsage(days = 7) {
  const root = path.join(os.homedir(), '.claude', 'projects');
  const since = Date.now() - days * 864e5;
  const seen = new Set();
  const byProject = {}, byModel = {}, byDay = {}, bySession = {};
  const total = { weighted: 0, messages: 0 };

  for (const file of walk(root)) {
    let st; try { st = fs.statSync(file); } catch { continue; }
    if (st.mtimeMs < since) continue;
    const folder = path.relative(root, file).split(path.sep)[0];
    let text; try { text = fs.readFileSync(file, 'utf8'); } catch { continue; }
    for (const line of text.split('\n')) {
      if (!line.includes('"usage"')) continue;
      let o; try { o = JSON.parse(line); } catch { continue; }
      const m = o.message; if (!m || !m.usage) continue;
      const t = Date.parse(o.timestamp); if (!(t >= since)) continue;
      const key = m.id || o.uuid; if (seen.has(key)) continue; seen.add(key);
      const u = m.usage;
      const model = (m.model || 'unknown').replace(/^claude-/, '');
      if (model === '<synthetic>') continue;
      const w = ((u.input_tokens || 0) * TYPE_WEIGHT.input + (u.output_tokens || 0) * TYPE_WEIGHT.output +
                 (u.cache_creation_input_tokens || 0) * TYPE_WEIGHT.cacheWrite + (u.cache_read_input_tokens || 0) * TYPE_WEIGHT.cacheRead) * MODEL_WEIGHT(model);
      const proj = niceProject(o.cwd, folder);
      const day = new Date(t).toISOString().slice(0, 10);
      for (const [bucket, k] of [[byProject, proj], [byModel, model], [byDay, day]]) {
        bucket[k] = bucket[k] || { weighted: 0, messages: 0 };
        bucket[k].weighted += w; bucket[k].messages++;
      }
      const sess = o.sessionId || file;
      bySession[sess] = bySession[sess] || { project: proj, weighted: 0, messages: 0, last: 0 };
      bySession[sess].weighted += w; bySession[sess].messages++; bySession[sess].last = Math.max(bySession[sess].last, t);
      total.weighted += w; total.messages++;
    }
  }
  const sort = (obj) => Object.entries(obj).map(([name, v]) => ({ name, ...v })).sort((a, b) => b.weighted - a.weighted);
  return {
    days, total, byProject: sort(byProject), byModel: sort(byModel),
    byDay: Object.entries(byDay).map(([name, v]) => ({ name, ...v })).sort((a, b) => a.name.localeCompare(b.name)),
    topSessions: sort(bySession).slice(0, 10),
  };
}

function codexUsage(days = 7) {
  const root = path.join(os.homedir(), '.codex', 'sessions');
  if (!fs.existsSync(root)) return { installed: false };
  const since = Date.now() - days * 864e5;
  const n = walk(root).filter(f => { try { return fs.statSync(f).mtimeMs >= since; } catch { return false; } }).length;
  return { installed: true, sessions: n };
}

if (require.main === module) {
  const days = Number(process.argv[2]) || 7;
  const result = { claude: claudeUsage(days), codex: codexUsage(days) };
  if (process.argv.includes('--json')) console.log(JSON.stringify(result));
  else console.log(JSON.stringify(result, null, 2));
}
