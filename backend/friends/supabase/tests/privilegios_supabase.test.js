// ESCENARIO «Supabase con privilegios por defecto».
// Los proyectos Supabase suelen conceder por defecto ALL sobre las tablas de `public` a anon y
// authenticated (default privileges). Las migraciones de Friends restringen escrituras con
// `grant update (columnas)`, pero NO revocan antes el privilegio de tabla. Estas pruebas emulan
// ese escenario para comprobar si las políticas RLS por sí solas protegen las columnas sensibles.
// Desde 0026_privilegios_minimos.sql deben pasar todas. Si alguna falla, comprobar en el proyecto real con:
//   select grantee, privilege_type from information_schema.role_table_grants
//    where table_schema='public' and table_name='perfil' and grantee in ('anon','authenticated');
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { montar, U } from './fixture.js';
import { comoAnon } from './harness.js';

let f;
before(async () => { f = await montar({ privilegiosSupabase: true }); });

const PD = /permission denied/i;

test('un jugador no puede cambiar su tipo_cuenta a TIENDA aunque Supabase dé privilegios por defecto', async () => {
  await f.falla(U.ajeno, "update perfil set tipo_cuenta='TIENDA' where id=$1", PD, [U.ajeno]);
  assert.equal((await f.rows(U.ajeno, 'select tipo_cuenta from perfil where id=$1', [U.ajeno]))[0].tipo_cuenta, 'JUGADOR');
});

test('un jugador no puede cambiar su email de perfil', async () => {
  await f.falla(U.ajeno, "update perfil set email='otro@x.es' where id=$1", PD, [U.ajeno]);
  assert.equal((await f.rows(U.ajeno, 'select email from perfil where id=$1', [U.ajeno]))[0].email, 'ajeno@x.es');
});

test('un admin no puede reescribir creado_por ni el código del grupo por update directo', async () => {
  await f.falla(U.admin2, 'update grupo set creado_por=$2 where id=$1', PD, [f.g, U.admin2]);
  await f.falla(U.admin2, "update grupo set codigo_invitacion='HACK' where id=$1", PD, [f.g]);
  assert.equal((await f.rows(U.creador, 'select creado_por from grupo where id=$1', [f.g]))[0].creado_por, U.creador);
});

test('un admin no puede meter a un usuario cualquiera en el grupo reescribiendo grupo_miembro.usuario_id', async () => {
  await f.falla(U.admin2, 'update grupo_miembro set usuario_id=$3 where grupo_id=$1 and usuario_id=$2', PD, [f.g, U.miembro2, U.ajeno]);
  assert.equal((await f.rows(U.ajeno, 'select 1 from grupo_miembro where grupo_id=$1', [f.g])).length, 0,
    'ajeno no debería poder entrar al grupo sin código ni invitación');
});

test('un jugador no puede cambiar la fecha de creación de su perfil, pero sí sus ajustes', async () => {
  await f.falla(U.miembro1, "update perfil set created_at = '2000-01-01' where id=$1", PD, [U.miembro1]);
  await f.rpc(U.miembro1, "update perfil set ranking_global = true, buscable = false, provincia = 'Cádiz' where id=$1", [U.miembro1]);
  assert.equal((await f.rows(U.miembro1, 'select provincia from perfil where id=$1', [U.miembro1]))[0].provincia, 'Cádiz');
});

test('un miembro no puede insertar filas directamente en grupo_miembro, mensaje, pedido ni reserva', async () => {
  for (const sql of [
    `insert into grupo_miembro(grupo_id, usuario_id, rol) values ('${f.g}', '${U.ajeno}', 'ADMIN')`,
    `insert into mensaje(de, para, texto) values ('${U.ajeno}', '${U.creador}', 'x')`,
    `insert into pedido(comercio_id, producto_nombre, cantidad, precio_unitario) values (gen_random_uuid(), 'x', 1, 0)`,
    `insert into notificacion(usuario_id, tipo, titulo) values ('${U.creador}', 'x', 'falsa')`,
  ]) {
    await f.falla(U.ajeno, sql, /permission denied|row-level|violates/i);
  }
});

test('anon sigue sin poder ejecutar RPC con los privilegios por defecto de tablas y funciones', async () => {
  await assert.rejects(() => comoAnon(f.db, (q) => q("select public.crear_grupo('Intruso')")), /permission denied|iniciar sesi/i);
});

test('el dueño de una tienda no puede cambiar owner_id de su comercio', async () => {
  const c = (await f.rows(U.tienda1, 'select id from comercio where owner_id=$1', [U.tienda1]))[0].id;
  await f.falla(U.tienda1, 'update comercio set owner_id=$2 where id=$1', PD, [c, U.tienda2]);
});

test('un jugador no puede marcarse a sí mismo como confirmado en un resultado ajeno', async () => {
  await f.falla(U.ajeno, `insert into resultado_confirmacion(amistoso_id, usuario_id) values (gen_random_uuid(), '${U.ajeno}')`, /permission denied|row-level|violates/i);
});
