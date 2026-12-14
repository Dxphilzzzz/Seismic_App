// Delete old /readings children so the Realtime Database doesn't fill up.
// The seismic node keeps its own full record on its SD card; Firebase only
// needs recent readings for the web and mobile apps (they load the last 500).
//
//   $env:GOOGLE_APPLICATION_CREDENTIALS = "C:\path\outside\repo\service-account.json"
//   $env:FIREBASE_PROJECT_ID  = "seismic-monitoring-system"
//   $env:FIREBASE_DATABASE_URL = "https://seismic-monitoring-system-default-rtdb.asia-southeast1.firebasedatabase.app"
//   npm run prune:readings -- --dry-run      # count only
//   npm run prune:readings                   # delete readings older than KEEP_DAYS (default 14)
//
// Keys written by the node are the reading's epoch-ms timestamp (13 digits),
// so "older than" is a key-range query. Keys that aren't 13-digit numbers
// (e.g. old test data) are left alone.

const { applicationDefault, initializeApp } = require('firebase-admin/app');
const { getDatabase } = require('firebase-admin/database');

const projectId = process.env.FIREBASE_PROJECT_ID;
const databaseURL = process.env.FIREBASE_DATABASE_URL;
const path = process.env.FIREBASE_READINGS_PATH || 'readings';
const keepDays = Number(process.env.KEEP_DAYS ?? 14);
const dryRun = process.argv.includes('--dry-run');
const CHUNK = 500;

async function main() {
  if (!projectId || !databaseURL) {
    throw new Error('Set FIREBASE_PROJECT_ID and FIREBASE_DATABASE_URL.');
  }
  if (!Number.isFinite(keepDays) || keepDays < 0) {
    throw new Error('KEEP_DAYS must be a number >= 0.');
  }

  initializeApp({ credential: applicationDefault(), projectId, databaseURL });
  const db = getDatabase();

  const cutoff = Date.now() - keepDays * 86400000;
  // 13-digit keys from 1000000000000 (2001) up to the cutoff.
  const start = '1000000000000';
  const end = String(Math.floor(cutoff));
  console.log(
    `${dryRun ? '[dry run] ' : ''}/${path}: readings older than ${new Date(cutoff).toISOString()} (${keepDays} days)`,
  );

  let total = 0;
  let last = null; // dry run: page past what was already counted
  for (;;) {
    let query = db.ref(path).orderByKey();
    query = last === null ? query.startAt(start) : query.startAfter(last);
    const snap = await query.endAt(end).limitToFirst(CHUNK).once('value');
    const all = Object.keys(snap.val() || {});
    if (all.length === 0) break;
    last = all[all.length - 1];
    const keys = all.filter((k) => /^\d{13}$/.test(k));
    if (!dryRun && keys.length) {
      const update = {};
      for (const k of keys) update[k] = null;
      await db.ref(path).update(update);
      last = null; // deleted keys are gone: start again from the beginning
    }
    total += keys.length;
    process.stdout.write(`\r  ${dryRun ? 'counted' : 'deleted'} ${total}`);
    if (all.length < CHUNK) break;
    if (!dryRun && keys.length === 0) break; // only non-node keys left in range
  }
  if (total) process.stdout.write('\n');
  console.log(`${dryRun ? 'Would delete' : 'Deleted'} ${total} readings.`);
}

main()
  .catch((error) => {
    console.error('Prune failed:', error.message || error);
    process.exitCode = 1;
  })
  .finally(() => process.exit());
