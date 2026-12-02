// Arnés de tests: PGlite (Postgres real en WASM) + emulación mínima de Supabase Auth.
import { PGlite } from '@electric-sql/pglite';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const dir = path.dirname(fileURLToPath(import.meta.url));
const migrations = path.join(dir, '..', 'migrations');

const SHIM = `
  create schema if not exists auth;
  create table auth.users (id uuid primary key, email text, raw_user_meta_data jsonb default '{}'::jsonb);
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
  create role authenticated nologin;
  create role anon nologin;
  create publication supabase_realtime;
  create schema if not exists storage;
  create table storage.buckets (id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
`;

export async function nuevaBD({ privilegiosSupabase = false } = {}) {
  const db = new PGlite();
  await db.exec(SHIM);
  if (privilegiosSupabase) {
    // Emula los «default privileges» que Supabase concede en el esquema public (todo a anon/authenticated).
    await db.exec("alter default privileges in schema public grant all on tables to anon, authenticated; alter default privileges in schema public grant all on sequences to anon, authenticated; alter default privileges in schema public grant all on functions to anon, authenticated;");
  }
  for (const f of readdirSync(migrations).filter((f) => f.endsWith('.sql')).sort()) {
    await db.exec(readFileSync(path.join(migrations, f), 'utf8'));
  }
  // permisos sobre esquema auth para auth.uid() desde el rol authenticated
  // los tests crean usuarios sueltos: salta la regla «solo por invitación» (se desactiva en el test de altas)
  await db.exec("set app.alta_libre = 'on'");
  await db.exec('grant usage on schema auth to authenticated; grant execute on function auth.uid() to authenticated;');
  return db;
}

/** Ejecuta `fn(q)` como usuario autenticado `uid` (o como superusuario si uid es null). */
export async function como(db, uid, fn) {
  await db.exec('reset role');
  if (uid) {
    await db.query("select set_config('request.jwt.claim.sub', $1, false)", [uid]);
    await db.exec('set role authenticated');
  } else {
    await db.query("select set_config('request.jwt.claim.sub', '', false)");
  }
  try {
    return await fn((sql, params) => db.query(sql, params));
  } finally {
    await db.exec('reset role');
    await db.query("select set_config('request.jwt.claim.sub', '', false)");
  }
}

/** Ejecuta `fn(q)` como visitante sin sesión (rol `anon` de Supabase). */
export async function comoAnon(db, fn) {
  await db.exec('reset role');
  await db.query("select set_config('request.jwt.claim.sub', '', false)");
  await db.exec('set role anon');
  try {
    return await fn((sql, params) => db.query(sql, params));
  } finally {
    await db.exec('reset role');
  }
}
