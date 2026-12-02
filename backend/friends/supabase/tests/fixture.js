// Datos comunes de las pruebas de Friends: una base nueva con un reparto de roles.
//   creador  → crea el grupo «Pádel» (ADMIN y creador intocable)
//   admin2   → administrador promovido
//   miembro1, miembro2 → miembros normales
//   ajeno    → jugador registrado que no pertenece al grupo
//   tienda1, tienda2   → cuentas de tipo TIENDA (cada una con su comercio)
import { nuevaBD, como } from './harness.js';

export const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
export const U = {
  creador: id(1), admin2: id(2), miembro1: id(3), miembro2: id(4), ajeno: id(5),
  tienda1: id(6), tienda2: id(7), otroAdmin: id(8),
};

export async function montar(opciones) {
  const db = await nuevaBD(opciones);
  const jugadores = ['creador', 'admin2', 'miembro1', 'miembro2', 'ajeno', 'otroAdmin'];
  for (const k of jugadores) {
    await db.query(
      "insert into auth.users(id, email, raw_user_meta_data) values ($1, $2, $3::jsonb)",
      [U[k], `${k}@x.es`, JSON.stringify({ nombre: k })]);
  }
  for (const k of ['tienda1', 'tienda2']) {
    await db.query(
      "insert into auth.users(id, email, raw_user_meta_data) values ($1, $2, $3::jsonb)",
      [U[k], `${k}@x.es`, JSON.stringify({ tipo_cuenta: 'TIENDA', nombre_tienda: `Tienda ${k}` })]);
  }
  const rows = (uid, sql, p) => como(db, uid, async (q) => (await q(sql, p)).rows);
  const rpc = (uid, sql, p) => como(db, uid, (q) => q(sql, p));
  const falla = (uid, sql, re, p) => rpc(uid, sql, p).then(
    () => { throw new Error(`Se esperaba un error ${re} pero la operación funcionó: ${sql}`); },
    (e) => { if (!re.test(String(e.message))) throw new Error(`Error distinto del esperado ${re}: ${e.message}`); });

  // Grupo «Pádel»: lo crea `creador`; admin2 se une y se promueve; miembro1/2 se unen.
  const g = (await rpc(U.creador, "select public.crear_grupo('Pádel', 'Grupo de pruebas') as id")).rows[0].id;
  const codigo = (await rows(U.creador, 'select codigo_invitacion c from grupo where id = $1', [g]))[0].c;
  for (const k of ['admin2', 'miembro1', 'miembro2']) {
    await rpc(U[k], 'select public.unirse_a_grupo($1)', [codigo]);
  }
  await rpc(U.creador, "update grupo_miembro set rol = 'ADMIN' where grupo_id = $1 and usuario_id = $2", [g, U.admin2]);
  // Un segundo grupo, ajeno al primero, con su propio administrador.
  const g2 = (await rpc(U.otroAdmin, "select public.crear_grupo('Tenis ajeno') as id")).rows[0].id;
  return { db, g, g2, codigo, rows, rpc, falla };
}

export const sets = (...pares) => JSON.stringify(pares.map(([local, visitante]) => ({ local, visitante })));
export const GANA_LOCAL = sets([6, 3], [6, 4]);
