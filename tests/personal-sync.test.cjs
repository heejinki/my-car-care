const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const html = fs.readFileSync(require('node:path').join(__dirname, '../index.html'), 'utf8');
const scripts = [...html.matchAll(/<script(?:\s[^>]*)?>([\s\S]*?)<\/script>/g)].map(m => m[1]).filter(Boolean);
const main = scripts.find(s => s.includes('function initSync()'));
const flush = async () => { for (let i = 0; i < 8; i++) await Promise.resolve(); };
function fixture(initial = {}) {
  const storage = new Map(Object.entries(initial));
  const calls = [], pending = [], timers = new Map();
  let timerId = 0;
  const context = {
    console, Date, JSON, navigator: { onLine: true },
    document: { readyState: 'loading', addEventListener() {}, getElementById() { return null; } },
    localStorage: { getItem: k => storage.get(k) || null, setItem: (k,v) => storage.set(k,String(v)), removeItem: k => storage.delete(k) },
    setTimeout: fn => { timers.set(++timerId,fn); return timerId; }, clearTimeout: id => timers.delete(id),
    window: { CARLOG_CONFIG: { supabaseUrl: 'test', supabaseAnonKey: 'public' }, addEventListener() {},
      supabase: { createClient: (url,key,options) => {
        calls.push({ options });
        return { rpc: (name,args) => { calls.push({name,args}); return { single: () => new Promise(resolve => pending.push(resolve)) }; } };
      } } }
  };
  vm.createContext(context);
  for (const script of scripts) new vm.Script(script);
  vm.runInContext(main.replace('  /* test hooks', `
    renderAll = function () {}; applyTheme = function () {}; toast = function () {};
    ticket = "test-session"; window.testSync = { initSync, pullRemote, pushRemote, save, sync, isDirty,
      loadCache: function () { state = load() || blankState(); },
      getState: function () { return state; },
      edit: function (name) { state.car.model = name; save(); } };
  /* test hooks`), context);
  const api = context.window.testSync;
  api.loadCache();
  return { api, storage, calls, pending, timers, async respond(data, error = null) { assert.ok(pending.length); pending.shift()({data,error}); await flush(); } };
}
const row = (at='2026-12-01T00:00:00+00:00') => ({ data: { car: { model: '기존 자동차' }, records: [{ id:'r1', item:'oil' }], fills: [] }, updated_at: at });
test('loads existing records after unlock without using old account cache', async () => {
  const f = fixture({ 'carlog.state.v1': JSON.stringify({car:{model:'다른 계정'}}), 'carlog.sync.dirty':'1' });
  f.api.initSync();
  assert.equal(f.api.sync.ready,false);
  assert.equal(f.calls[0].options.auth.persistSession,false);
  assert.equal(f.calls[1].args.ticket,'test-session');
  assert.equal(f.calls[1].name,'carlog_read_locked');
  await f.respond(row());
  assert.equal(f.api.getState().car.model,'기존 자동차');
  assert.equal(f.api.getState().records.length,1);
  assert.equal(f.api.sync.ready,true);
  assert.ok(f.storage.get('carlog.state.v1').includes('다른 계정'));
  assert.equal(f.calls.length,2);
});
test('failed or empty initial read never permits a write', async () => {
  for (const error of [null,{code:'PGRST202'}]) {
    const f = fixture(); f.api.initSync(); await f.respond(null,error);
    assert.equal(f.api.sync.ready,false);
    f.api.pushRemote();
    assert.equal(f.calls.length,2);
    assert.equal(f.api.sync.status,'error');
  }
});
test('save uses the fetched revision and keeps dirty data until acknowledged', async () => {
  const f=fixture(); f.api.initSync(); await f.respond(row());
  f.api.edit('변경'); f.api.pushRemote();
  assert.equal(f.api.isDirty(),true);
  assert.equal(f.calls.at(-1).args.expected_updated_at,row().updated_at);
  assert.equal(f.calls.at(-1).args.new_data.car.model,'변경');
  await f.respond({updated_at:'revision-2'});
  assert.equal(f.api.isDirty(),false);
  assert.equal(f.storage.get('carlog.personal.revision'),'revision-2');
});
test('edits during a pending write are saved in a second request', async () => {
  const f=fixture(); f.api.initSync(); await f.respond(row());
  f.api.edit('첫 수정'); f.api.pushRemote(); f.api.edit('두 번째 수정');
  await f.respond({updated_at:'revision-2'});
  assert.equal(f.calls.at(-1).args.new_data.car.model,'두 번째 수정');
  assert.equal(f.calls.at(-1).args.expected_updated_at,'revision-2');
  assert.equal(f.api.isDirty(),true);
  await f.respond({updated_at:'revision-3'});
  assert.equal(f.api.isDirty(),false);
});
test('write conflict preserves local records and prevents automatic overwrite', async () => {
  const f=fixture(); f.api.initSync(); await f.respond(row());
  f.api.edit('로컬 변경'); f.api.pushRemote();
  await f.respond(null,{code:'P0001'});
  assert.equal(f.api.isDirty(),true); assert.equal(f.api.sync.status,'conflict');
  const count=f.calls.length; f.api.pushRemote(); assert.equal(f.calls.length,count);
  f.api.pullRemote(false,true); await f.respond(row('revision-2'));
  assert.equal(f.api.getState().car.model,'기존 자동차');
  assert.equal(f.api.isDirty(),false);
});
test('offline cached records remain editable and failed writes stay dirty', async () => {
  const f=fixture({ 'carlog.personal.state.v1':JSON.stringify(row().data), 'carlog.personal.revision':row().updated_at });
  f.api.initSync(); await f.respond(null,{code:'network'});
  assert.equal(f.api.sync.ready,true);
  f.api.edit('오프라인'); f.api.pushRemote(); await f.respond(null,{code:'network'});
  assert.equal(f.api.isDirty(),true);
  assert.equal(f.api.getState().car.model,'오프라인');
});
test('reload with dirty cache detects a newer server record without replacing either', async () => {
  const f=fixture({ 'carlog.personal.state.v1':JSON.stringify({car:{model:'미저장'}}), 'carlog.personal.revision':'old', 'carlog.personal.dirty':'1' });
  f.api.initSync(); await f.respond(row());
  assert.equal(f.api.sync.status,'conflict');
  assert.equal(f.api.getState().car.model,'미저장');
  assert.equal(f.api.isDirty(),true); assert.equal(f.calls.length,2);
});
