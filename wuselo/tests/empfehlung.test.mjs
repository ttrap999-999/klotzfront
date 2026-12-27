// node --test tests/empfehlung.test.mjs
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import ts from 'typescript'
const js = ts.transpileModule(readFileSync(new URL('../src/lib/empfehlung.ts', import.meta.url), 'utf8'), { compilerOptions: { module: 'esnext', target: 'es2022' } }).outputText
const { empfehle } = await import('data:text/javascript,' + encodeURIComponent(js))
const jetzt = Date.now()
const v = (id, tag, mehr = {}) => ({ id, user_id: 'p' + id, hashtags: [tag], duration: 10, likes_count: 0, views_count: 0, watch_seconds: 0, created_at: new Date(jetzt).toISOString(), ...mehr })
const leer = { ich: 'ich', gemocht: [], gesehen: [], folge: new Set() }
const reihe = (videos, s) => empfehle(videos, { ...leer, ...s }, jetzt, () => 0).map((x) => x.id)
test('Likes ziehen passende Hashtags nach vorn', () => assert.equal(reihe([v('1', 'auto'), v('2', 'hund'), v('3', 'auto')], { gemocht: [v('9', 'hund')] })[0], '2'))
test('lange Wiedergabe zieht nach vorn, Wegwischen nach hinten', () => {
  const r = reihe([v('1', 'auto'), v('2', 'meer'), v('3', 'hund')], { gesehen: [{ video: v('8', 'hund'), seconds: 20 }, { video: v('9', 'auto'), seconds: 0.5 }] })
  assert.deepEqual(r, ['3', '2', '1'])
})
test('Gesehenes und Eigenes rutscht nach hinten, nichts geht verloren', () => {
  const a = v('1', 'x'), b = v('2', 'y'), c = v('3', 'z', { user_id: 'ich' })
  assert.deepEqual(reihe([c, a, b], { gesehen: [{ video: a, seconds: 5 }] }), ['2', '1', '3'])
})
test('Beliebtes schlägt Unbeliebtes', () => assert.equal(reihe([v('1', 'a', { views_count: 50, watch_seconds: 50 }), v('2', 'a', { views_count: 50, likes_count: 30, watch_seconds: 500 })])[0], '2'))
