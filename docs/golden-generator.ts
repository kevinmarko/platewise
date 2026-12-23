/** Writes the golden files that prove the Swift training rules match this engine.
 *  Kept in ios/docs. To run it again: copy it to app/tests/zz_golden.test.ts, then in app/
 *  TZ=America/New_York npx vitest run tests/zz_golden.test.ts  (and delete the copy). */
import { mkdirSync, writeFileSync } from 'node:fs';
import { expect, it } from 'vitest';
import { EXERCISES } from '../src/data/exercises';
import * as C from '../src/coach';
import { isAssisted, isBallistic, isBand, isHeavyLift, isKettlebell, suitsLightStart, usesOwnBar } from '../src/coach/traits';
import type { Equipment, Exercise, Limitation, Profile, Routine, RoutineExercise, Session, SessionExercise, SetLog, Unit } from '../src/types';
import { weekStart } from '../src/lib/util';

const OUT = process.env.GOLDEN_OUT ?? '/home/claude/ios/PlatewiseKit/Tests/PlatewiseKitTests/Goldens';
const LB = 0.45359237; const DAY = 86_400_000;
let seed = 20261223;
const rnd = () => { seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const int = (a: number, b: number) => a + Math.floor(rnd() * (b - a + 1));
const pick = <T,>(a: readonly T[]): T => a[Math.floor(rnd() * a.length)];
const yes = (p: number) => rnd() < p;
const some = <T,>(a: readonly T[], p: number) => a.filter(() => yes(p));

const c = (id: string, o: Partial<Exercise>): Exercise => ({ id, name: id, pattern: 'isolation', primary: [], secondary: [], equipment: [], loading: 'single', measure: 'reps', compound: false, stresses: [], minExperience: 'new', cues: [], custom: true, ...o });
/** What the custom form and CSV import can produce, plus names that test the word matching. */
const CUSTOM: Exercise[] = [
  c('imported-empty', { name: 'Imported thing', equipment: ['bodyweight'], loading: 'bodyweight' }),
  c('imported-bar', { name: 'Zercher Squat', loading: 'barbell' }),
  c('Custom_Upper', { name: 'É-bar curl', primary: ['biceps'], equipment: ['barbell'], loading: 'barbell' }),
  c('custom-1', { name: 'ASSISTED dip', pattern: 'v-push', primary: ['triceps', 'chest'], equipment: ['machine'], loading: 'stack', compound: true }),
  c('custom-10', { name: 'Unassisted pull', pattern: 'v-pull', primary: ['lats'], equipment: ['machine'], loading: 'stack', compound: true }),
  c('custom-2', { name: 'Kettlebell swing', pattern: 'hinge', primary: ['glutes'], equipment: ['kettlebell'], loading: 'single', compound: true }),
  c('custom-3', { name: 'T-Bar row', pattern: 'h-pull', primary: ['back'], secondary: ['biceps'], equipment: ['barbell'], loading: 'barbell', compound: true }),
  c('custom-4', { name: 'Trap bar pull', pattern: 'hinge', primary: ['glutes', 'hamstrings'], equipment: ['barbell', 'machine'], loading: 'barbell', compound: true }),
  c('custom-5', { name: 'Loaded wall sit', pattern: 'squat', primary: ['quads'], equipment: ['dumbbell'], loading: 'per-hand', measure: 'seconds', compound: true }),
  c('custom-6', { name: 'Band press', pattern: 'h-push', primary: ['chest'], equipment: ['band'], loading: 'bodyweight', compound: true }),
  c('custom-7', { name: '🏋️ press', pattern: 'v-push', primary: ['shoulders'], equipment: ['barbell'], loading: 'barbell', compound: true }),
  c('custom-8', { name: 'Kettlebell front carry', pattern: 'carry', primary: ['core'], equipment: ['kettlebell'], loading: 'per-hand', measure: 'seconds', compound: true }),
  c('custom-9', { name: 'Shoulder tap hold', equipment: ['bodyweight'], loading: 'bodyweight', measure: 'seconds' }),
];
const NAMES = ['Assisted', 'assisted-dip', 'unassisted dip', 'assistedé dip', 'éassisted dip', 'assisted_dip', 'RDL', 'rdls', 'Single-leg rdl', 'Cleanup', 'Hang clean', 'unclean', 'Shop', 'Hop', 'Box JUMPS', 'jerk', 'Situp', 'sit up', 'Sit-Up', 'sit--up', 'Side  bend', 'T-bar', 'tbar', 'Romanian deadlift', 'Good morning', 'goodmorning', 'Push press', 'Hip Thrust', 'Kelvin swing', 'ſnatch', 'mountain climbers', 'Backswing', ''].map((name, i) => c(`n${i}`, { name, loading: i % 2 ? 'stack' : 'barbell', pattern: 'hinge', compound: true }));
const LIB = [...EXERCISES, ...CUSTOM];
const byId = new Map(LIB.map((e) => [e.id, e]));

const GEAR: Equipment[] = ['bodyweight', 'barbell', 'dumbbell', 'machine', 'cable', 'kettlebell', 'band', 'pullup-bar', 'bench'];
const LIMITS: Limitation[] = ['knee', 'lower-back', 'shoulder', 'elbow', 'wrist', 'hip', 'neck', 'ankle'];
const NOW = new Date(2026, 8, 16, 12).getTime();
const prof = (o: Partial<Profile> = {}): Profile => {
  const unit: Unit = o.unit ?? pick(['lb', 'kg'] as const);
  return {
    id: 'me', unit, goal: 'general', experience: 'intermediate', daysPerWeek: 3, sessionMinutes: 60, equipment: GEAR, limitations: [], coachId: 'june',
    screening: { symptoms: false, condition: false, active: true, pregnantOrSurgery: false, under18: false }, screeningAt: NOW - 30 * DAY,
    barKg: unit === 'lb' ? pick([45, 45, 45, 35, 33, 15]) * LB : pick([20, 20, 20, 15, 10]), smallestPlateKg: unit === 'lb' ? pick([2.5, 2.5, 1.25, 5]) * LB : pick([1.25, 1.25, 0.5, 2.5]),
    sound: true, keepAwake: true, deloads: true, createdAt: NOW - 300 * DAY, ...o,
  };
};
const screen = (): Profile['screening'] => ({ symptoms: yes(0.06), condition: yes(0.2), active: yes(0.75), pregnantOrSurgery: yes(0.1), under18: yes(0.1), ...(yes(0.6) ? { clearedByClinician: yes(0.8) } : {}) });

// ---- compact encoding (the Swift tests hold the matching decoder) ----
const TYPES = ['warmup', 'working', 'drop', 'failure'];
const packSet = (s: SetLog) => [TYPES.indexOf(s.type), s.weightKg, s.reps, s.rir ?? null, (s.done ? 1 : 0) + (s.pain ? 2 : 0) + (s.pain === false ? 4 : 0)];
const packTarget = (t: NonNullable<SessionExercise['target']>) => [t.sets, t.repLo, t.repHi, t.rir, t.restSec];
const packSession = (s: Session) => ({
  i: s.id, t: s.startedAt, e: s.endedAt, d: s.isDeload, f: s.fatigue, r: s.routineId,
  x: s.exercises.map((e) => ({ i: e.exerciseId, t: e.target && packTarget(e.target), p: e.prescription && { w: e.prescription.weightKg, r: e.prescription.reps, q: e.prescription.rir, d: e.prescription.decision }, s: e.sets.map(packSet) })),
});
const table = <T,>() => { const all: T[] = []; const at = new Map<string, number>(); return { all, add: (v: T) => { const k = JSON.stringify(v); if (!at.has(k)) { at.set(k, all.length); all.push(v); } return at.get(k)!; } }; };
let bytes = 0;
const save = (name: string, data: unknown) => { mkdirSync(OUT, { recursive: true }); const s = JSON.stringify(data); bytes += s.length; writeFileSync(`${OUT}/${name}.json`, s); };

let uid = 0;
const mkSet = (kg: number, reps: number, rir?: number, o: Partial<SetLog> = {}): SetLog => ({ id: `s${uid++}`, type: 'working', weightKg: kg, reps, ...(rir === undefined ? {} : { rir }), done: true, ...o });
const mkSession = (at: number, exercises: SessionExercise[], o: Partial<Session> = {}): Session => ({ id: `w${uid++}`, name: 'Day', startedAt: at, endedAt: at + 3_600_000, exercises, ...o });
type T = NonNullable<SessionExercise['target']>;
const range = (ex: Exercise): [number, number] => pick(ex.measure === 'seconds' ? [[20, 45], [30, 45], [30, 60]] as const : [[3, 6], [5, 5], [6, 8], [6, 10], [8, 12], [10, 15], [1, 3]] as const) as [number, number];
const target = (ex: Exercise): T => { const [repLo, repHi] = range(ex); return { sets: int(1, 5), repLo, repHi, rir: int(0, 4), restSec: pick([60, 90, 120, 150, 180]) }; };
function weight(ex: Exercise, p: Profile): number {
  const show = (v: number) => (p.unit === 'kg' ? v : v * LB);
  if (ex.loading === 'bodyweight') return yes(0.65) ? 0 : show(pick(p.unit === 'kg' ? [2.5, 5, 10, 20] : [5, 10, 25, 45]));
  if (yes(0.04)) return 0;
  if (yes(0.12)) return Math.round(rnd() * 12000) / 100; // off the grid, or logged in the other unit
  if (ex.equipment.includes('kettlebell')) return show(pick(p.unit === 'kg' ? [8, 12, 16, 24, 32, 48, 52] : [18, 26, 35, 53, 70, 106, 115]));
  if (ex.loading === 'barbell') return p.barKg + show(pick(p.unit === 'kg' ? [0, 2.5, 5, 20, 40, 60, 82.5, 120] : [0, 5, 10, 50, 90, 140, 180, 270]));
  return show(pick(p.unit === 'kg' ? [2, 2.5, 5, 7.5, 10, 14, 20, 24, 40, 75] : [5, 10, 15, 20, 25, 35, 50, 80, 120, 200]));
}

// ---- prescribe ----
const profiles = table<Profile>();
const cases: unknown[] = []; const shapes = new Map<string, number>();
function record(re: RoutineExercise, ex: Exercise, sessions: Session[], profile: Profile, now: number) {
  const o = C.prescribe({ re, exercise: ex, sessions, profile, now });
  const shape = o.decision + ' ' + o.reason.replace(/\d+(\.\d+)?/g, '#').replace(/(#, )*# and #/g, '#').split(ex.name.slice(1)).join('X');
  shapes.set(shape, (shapes.get(shape) ?? 0) + 1);
  cases.push({ e: ex.id, r: [re.sets, re.repLo, re.repHi, re.rir, re.restSec], p: profiles.add(profile), n: now, s: sessions.map(packSession), o: { w: o.weightKg, r: o.reps, q: o.rir, d: o.decision, t: o.reason } });
  return o;
}
const POOL: Profile[] = Array.from({ length: 160 }, (_, i) => prof({
  ...(i % 5 === 0 ? { screening: screen() } : {}), ...(i % 9 === 1 ? { deloadUntil: NOW + 3 * DAY } : {}), ...(i % 16 === 2 ? { suggestWeights: false } : i % 16 === 3 ? { suggestWeights: true } : {}), ...(i % 13 === 0 ? { deloadUntil: NOW - 30 * DAY } : {}),
}));
const reFrom = (ex: Exercise, t: T): RoutineExercise => ({ id: 'e', exerciseId: ex.id, ...t });
const special = [...LIB.filter((e) => isAssisted(e) || isBand(e) || isKettlebell(e) || e.measure === 'seconds' || usesOwnBar(e)), ...CUSTOM];

function randomHistory(ex: Exercise, p: Profile, t: T): Session[] {
  const out: Session[] = []; let days = yes(0.07) ? int(22, 260) : int(1, 9); const n = pick([0, 1, 1, 2, 2, 3, 3, 4]);
  let kg = weight(ex, p); const hurts = yes(0.15); const steady = yes(0.6); const style = pick(['any', 'top', 'beyond', 'miss', 'low', 'in']);
  for (let i = 0; i < n; i++) {
    const then: T = steady || yes(0.6) ? t : target(ex);
    if (!steady && yes(0.5)) kg = weight(ex, p);
    const mode = yes(0.75) ? style : pick(['any', 'top', 'beyond', 'miss', 'low', 'in']);
    const sets: SetLog[] = [];
    if (yes(0.15)) sets.push(mkSet(kg * 0.5, 5, undefined, { type: 'warmup' }));
    const count = yes(0.8) ? then.sets : int(1, 6); const rirs = yes(0.65); const wide = ex.measure === 'seconds' ? 5 : 1;
    for (let k = 0; k < count; k++) {
      const reps = mode === 'top' ? then.repHi + int(0, 1) * wide : mode === 'beyond' ? then.repHi + int(3, 5) * wide : mode === 'miss' ? then.repLo - int(0, 2) * wide : mode === 'low' ? then.repLo - int(2, 6) * wide : mode === 'in' ? int(then.repLo, then.repHi) : int(1, then.repHi + 3);
      sets.push(mkSet(yes(0.08) ? kg * pick([0.9, 1.05, 1.1]) : kg, Math.max(0, reps), rirs && yes(0.9) ? (yes(0.7) ? int(then.rir, 5) : int(0, 2)) : undefined, {
        ...(yes(0.04) ? { type: pick(['drop', 'failure', 'warmup'] as const) } : {}), ...(yes(0.03) ? { done: false } : {}), ...(hurts && yes(0.35) ? { pain: true } : yes(0.03) ? { pain: false } : {}),
      }));
    }
    const rx = yes(0.45) ? { weightKg: yes(0.08) ? null : kg, reps: Array<number>(int(1, then.sets)).fill(yes(0.8) ? then.repLo : Math.max(1, Math.round(then.repLo * 0.6))), rir: yes(0.75) ? then.rir : 4, decision: pick(['start', 'hold', 'add-reps', 'add-weight', 'back-off'] as const), reason: '' } : undefined;
    const se: SessionExercise = { id: 'x', exerciseId: ex.id, ...(yes(0.92) ? { target: then } : {}), ...(rx ? { prescription: rx } : {}), sets };
    const list = [se]; if (yes(0.05)) list.push({ ...se, sets: sets.slice(0, 2) }); if (yes(0.05)) list.unshift({ id: 'y', exerciseId: 'other', sets: [mkSet(20, 8)] });
    out.push(mkSession(NOW - days * DAY + int(-5, 5) * 3_600_000, list, { ...(yes(0.06) ? { isDeload: true } : {}), ...(yes(0.02) ? { endedAt: undefined } : {}) }));
    days += yes(0.06) ? int(22, 90) : int(2, 8);
  }
  if (yes(0.04)) out.reverse();
  return out;
}
/** A lifter who follows the advice for a while, so that prescriptions and results depend on each other. */
function followed(ex: Exercise, p: Profile, steps: number) {
  let t = target(ex); let hist: Session[] = []; let now = NOW - steps * 4 * DAY; let kg = weight(ex, p); const skill = pick([-3, -1, 0, 0, 1, 2]); const speaks = yes(0.6);
  for (let i = 0; i < steps; i++) {
    now += yes(0.03) ? int(22, 200) * DAY : int(2, 5) * DAY;
    if (yes(0.05)) t = target(ex);
    const rx = record(reFrom(ex, t), ex, hist, p, now);
    kg = rx.weightKg ?? kg; const unit = ex.measure === 'seconds' ? 5 : 1;
    const sets = rx.reps.map((r) => mkSet(kg, Math.max(1, r + unit * (skill + pick([-1, 0, 0, 0, 1]))), speaks ? Math.max(0, rx.rir + pick([-2, -1, 0, 0, 1])) : undefined, yes(0.01) ? { pain: true } : {}));
    hist = [mkSession(now, [{ id: 'x', exerciseId: ex.id, target: t, prescription: rx, sets }], (p.deloadUntil ?? 0) > now ? { isDeload: true } : {}), ...hist].slice(0, 4);
  }
}

it('writes golden files', () => {
  expect(new Date(2026, 6, 1).getTimezoneOffset()).toBe(240); // TZ must be America/New_York
  for (const p of POOL) for (let i = 0; i < 14; i++) { const ex = yes(0.35) ? pick(special) : pick(LIB); const t = target(ex); record(reFrom(ex, yes(0.8) ? t : target(ex)), ex, randomHistory(ex, p, t), p, NOW); }
  for (let i = 0; i < 170; i++) followed(yes(0.35) ? pick(special) : pick(LIB), pick(POOL), 8);
  save('prescribe', { profiles: profiles.all, cases });
  writeFileSync('/tmp/shapes.txt', [...shapes].sort((a, b) => b[1] - a[1]).map(([k, n]) => `${n} ${k}`).join('\n'));

  // ---- small functions ----
  save('library', LIB);
  const some8 = POOL.slice(0, 24);
  save('small', {
    profiles: some8, names: NAMES,
    traits: [...LIB, ...NAMES].map((e) => [e.id, [isAssisted(e), isBand(e), isKettlebell(e), usesOwnBar(e), isHeavyLift(e), isBallistic(e), suitsLightStart(e), C.getsWarmup(150, e), C.getsWarmup(149, e)].map(Number).join('')]),
    bars: LIB.map((e) => [e.id, C.barFor(e, some8[0]), C.barFor(e, some8[1])]).map(([id, a, b]) => ({ id, a, b })),
    warmups: LIB.filter((e) => e.compound).flatMap((e) => Array.from({ length: 3 }, () => { const p = int(0, 23); const kg = Math.round(rnd() * (yes(0.3) ? 4000 : 22000)) / 100; return { e: e.id, p, kg, o: C.warmupSets({ workingKg: kg, exercise: e, profile: some8[p] }) }; })),
    e1rm: [[100, 5], [0, 5], [100, 0], [100, 1], [60.5, 12], [60.5, 20], [-5, 3], [83.2, 2]].map(([w, r]) => ({ w, r, o: C.e1rm(w, r) })),
    screening: Array.from({ length: 96 }, (_, i) => { const b = (k: number) => !!(i & (1 << k)); const a = { symptoms: b(0), condition: b(1), active: b(2), pregnantOrSurgery: b(3), under18: b(4), ...(i >= 64 ? {} : { clearedByClinician: b(5) }) }; return { a, o: C.assessScreening(a) }; }),
    sortedIds: ['a-b', 'ab', 'a1', 'a', 'B', 'b', 'A', 'a_b', 'custom-10', 'custom-2', 'custom-1', 'a b', '3f2a-11', '3f2a11', 'Ab', 'aB', 'AB', 'a.b', ...LIB.map((e) => e.id)].sort((a, b) => a.localeCompare(b)),
    styles: C.COACHES.map(({ id, name, role, goal, bestFor, approach }) => ({ id, name, role, goal, bestFor, approach })),
  });

  // ---- buildPlan ----
  const reword = (s: string) => s.replace(/\bplan(s?)\b/g, 'routine$1').replace(/\b[Cc]oach\b/g, 'instructor'); // as RoutineScreen shows it
  const coaches = ['mara', 'dex', 'june', 'ivo'] as const; const goals = ['strength', 'muscle', 'general'] as const; const levels = ['new', 'novice', 'intermediate', 'advanced'] as const;
  const plans = Array.from({ length: 560 }, (_, i) => {
    const p = prof({
      unit: i % 2 ? 'lb' : 'kg', goal: goals[i % 3], experience: levels[int(0, 3)], coachId: coaches[i % 4], daysPerWeek: (2 + (i % 5)) as Profile['daysPerWeek'], sessionMinutes: pick([15, 20, 30, 45, 45, 60, 60, 75, 90]),
      equipment: i % 3 === 0 ? GEAR : i % 3 === 1 ? pick([['bodyweight'], [], ['bodyweight', 'dumbbell'], ['bodyweight', 'band'], ['bodyweight', 'dumbbell', 'bench'], ['bodyweight', 'barbell', 'bench'], ['bodyweight', 'kettlebell', 'pullup-bar']] as Equipment[][]) : some(GEAR, 0.6),
      limitations: yes(0.45) ? some(LIMITS, pick([0.15, 0.3, 0.7])) : [], ...(yes(0.3) ? { screening: screen() } : {}), ...(yes(0.03) ? { screeningAt: pick([0, NOW - 366 * DAY, NOW - 365 * DAY]) } : {}),
    });
    const lib = i % 40 === 7 ? 1 : i % 40 === 8 ? 2 : i % 40 === 9 ? 3 : 0; // all, reversed, custom only, none
    const use = [LIB, [...LIB].reverse(), CUSTOM, [] as Exercise[]][lib];
    let o: unknown;
    try {
      const r = C.buildPlan(p, use, NOW);
      o = { id: r.id, name: r.name, coachId: r.coachId, goal: r.goal, why: (r.rationale ?? []).map(reword), days: r.days.map((d) => ({ n: d.name, x: d.exercises.map((e) => [e.exerciseId, e.sets, e.repLo, e.repHi, e.rir, e.restSec, e.supersetGroup ?? ''].join('|')) })) };
    } catch (e) { o = { error: (e as Error).message }; }
    return { p, lib, o };
  });
  save('routines', { now: NOW, cases: plans });

  // ---- substitutes ----
  const subProfiles = Array.from({ length: 12 }, (_, i) => prof({ equipment: i % 3 ? some(GEAR, 0.7) : GEAR, limitations: i % 2 ? some(LIMITS, 0.2) : [], experience: levels[i % 4] }));
  save('substitutes', { profiles: subProfiles, cases: LIB.flatMap((e, i) => [0, 1].map((k) => { const p = k ? (i * 5 + 1) % 12 : (i % 4) * 3; return { e: e.id, p, o: C.substitutes({ exercise: e, library: LIB, profile: subProfiles[p] }).map((s) => [s.exercise.id, s.why]) }; })) });

  // ---- whole training logs: deload, volume, records, reviews ----
  const logs: unknown[] = []; const compounds = LIB.filter((e) => e.compound);
  for (let i = 0; i < 110; i++) {
    const p = prof({ goal: pick(goals), daysPerWeek: int(2, 6) as Profile['daysPerWeek'], activeRoutineId: 'r1', ...(yes(0.1) ? { deloads: false } : {}), ...(yes(0.2) ? { screening: screen() } : {}) });
    // Around both clock changes, new year and an ordinary week.
    const now = pick([new Date(2026, 2, 10, 9), new Date(2026, 2, 8, 23), new Date(2026, 10, 3, 18), new Date(2026, 10, 1, 1, 30), new Date(2027, 0, 2, 7), new Date(2026, 8, 16, 12), new Date(2026, 8, 14, 0)]).getTime();
    if (yes(0.12)) p.deloadUntil = now + int(-20, 5) * DAY; if (yes(0.12)) p.lastDeloadAt = now - int(3, 40) * DAY; if (yes(0.1)) p.deloadSnoozedAt = now - int(1, 12) * DAY;
    const moves = [pick(compounds), pick(compounds), pick(compounds), pick(LIB), pick(special)].map((ex) => ({ ex, t: target(ex), kg: weight(ex, p) }));
    const story = pick(['steady', 'steady', 'stall', 'drift', 'tired', 'random']); const perWeek = int(1, p.daysPerWeek); const length = int(1, 16); const list: Session[] = [];
    for (let k = 0; k < length; k++) {
      const at = now - Math.round((k * 7 / perWeek + 0.2 + rnd() * 0.6) * DAY); const early = length - k;
      const day = moves.filter(() => yes(story === 'stall' || story === 'drift' ? 0.95 : 0.6));
      list.push(mkSession(at, day.map(({ ex, t, kg }) => {
        const w = story === 'steady' && ex.loading !== 'bodyweight' ? kg + Math.floor(early / 3) * 2.5 : kg;
        const reps = story === 'stall' && k < 3 ? t.repLo - 1 : story === 'random' ? int(1, t.repHi + 3) : int(t.repLo, t.repHi);
        const rir = story === 'drift' ? (ex === moves[0].ex ? Math.min(5, 1 + Math.floor(k / perWeek)) : undefined) : yes(0.5) ? int(0, 4) : undefined;
        return { id: 'x', exerciseId: ex.id, ...(yes(0.93) ? { target: t } : {}), sets: Array.from({ length: t.sets }, () => mkSet(yes(0.1) ? w * 1.05 : w, Math.max(0, story === 'drift' ? t.repLo : reps), rir, { ...(yes(0.08) ? { type: pick(['warmup', 'drop', 'failure'] as const) } : {}), ...(yes(0.04) ? { done: false } : {}), ...(yes(0.01) ? { pain: true } : {}) })) };
      }), { ...(yes(0.6) ? { routineId: 'r1' } : yes(0.5) ? { routineId: 'r2' } : {}), ...(yes(0.04) ? { isDeload: true } : {}), ...(story === 'tired' ? { fatigue: int(3, 5) as 3 } : yes(0.3) ? { fatigue: int(1, 5) as 3 } : {}), ...(yes(0.02) ? { endedAt: undefined } : {}) }));
    }
    list.sort((a, b) => b.startedAt - a.startedAt);
    const weeks = [0, 1, 3].map((k) => weekStart(now - k * 7 * DAY));
    logs.push({
      p, now, s: list.map(packSession),
      deload: C.checkDeload({ sessions: list, library: LIB, profile: p, now }),
      volume: weeks.map((w) => ({ w, o: C.weeklyVolume({ sessions: list, library: LIB, profile: p, weekStartMs: w }) })),
      records: C.personalRecords(list, LIB), bests: C.currentBests(list, LIB),
      reviews: [0, 1, 2, 5].filter((k) => k < list.length).map((k) => ({ k, at: list[k].startedAt + 4_000_000, o: C.reviewSession({ session: list[k], previous: list.slice(k + 1), library: LIB, profile: p, now: list[k].startedAt + 4_000_000 }) })),
    });
  }
  save('logs', logs);

  // ---- editor helpers ----
  save('editor', Array.from({ length: 300 }, (_, i) => {
    const days = Array.from({ length: int(0, 5) }, (_, d) => ({ id: `d${d}`, name: pick(['Push', 'pull day', 'Legs', 'énergie', '3 day']), exercises: yes(0.12) ? [] : Array.from({ length: int(1, 9) }, (_, k): RoutineExercise => { const ex = pick(LIB); return { id: `e${k}`, exerciseId: yes(0.03) ? 'gone' : ex.id, ...target(ex), sets: i % 6 === 0 ? int(4, 9) : int(1, 5), ...(yes(0.4) ? { supersetGroup: pick(['A', 'B', '']) } : {}) }; }) }));
    const r: Routine = { id: 'r', name: 'R', goal: 'general', days, createdAt: 0, updatedAt: 0 };
    return { days: days.map((d) => ({ n: d.name, x: d.exercises.map((e) => [e.exerciseId, e.sets, e.repLo, e.repHi, e.rir, e.restSec, e.supersetGroup ?? '-'].join('|')) })), minutes: days.map((d) => C.estimateMinutes(d.exercises)), hints: C.checkRoutine(r, LIB) };
  }));
  expect(bytes).toBeLessThan(6_000_000);
}, 120_000);
