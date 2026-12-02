// ROL: visitante sin sesión (anon) y petición autenticada sin usuario.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { montar, U } from './fixture.js';
import { comoAnon } from './harness.js';

let f;
before(async () => { f = await montar(); });
const anon = (sql, p) => comoAnon(f.db, (q) => q(sql, p));

for (const tabla of ['perfil', 'grupo', 'grupo_miembro', 'liga', 'partido', 'amistoso', 'mensaje',
                     'pedido', 'reserva', 'notificacion', 'contacto', 'comercio', 'producto', 'pista']) {
  test(`anon no puede leer la tabla ${tabla}`, async () => {
    await assert.rejects(() => anon(`select * from public.${tabla} limit 1`), /permission denied/i);
  });
}

for (const [nombre, sql] of [
  ['crear_grupo', "select public.crear_grupo('Intruso')"],
  ['unirse_a_grupo', "select public.unirse_a_grupo('AAAAAAAAAA')"],
  ['ranking_global', 'select * from public.ranking_global()'],
  ['buscar_jugadores', 'select * from public.buscar_jugadores()'],
  ['enviar_mensaje', `select public.enviar_mensaje('${U.miembro1}', 'hola')`],
  ['solicitar_pedido', `select public.solicitar_pedido('${U.ajeno}', 1)`],
  ['reservar_pista', `select public.reservar_pista('${U.ajeno}', now() + interval '2 day')`],
  ['pedidos_recibidos', 'select * from public.pedidos_recibidos()'],
  ['estadisticas_mias', 'select * from public.estadisticas_mias()'],
]) {
  test(`anon no puede ejecutar ${nombre}`, async () => {
    await assert.rejects(() => anon(sql), /permission denied/i);
  });
}

test('petición autenticada sin usuario (JWT sin sub): crear_grupo exige iniciar sesión', async () => {
  await f.db.exec('reset role');
  await f.db.query("select set_config('request.jwt.claim.sub', '', false)");
  await f.db.exec('set role authenticated');
  try {
    await assert.rejects(() => f.db.query("select public.crear_grupo('Fantasma')"), /iniciar sesi/i);
  } finally {
    await f.db.exec('reset role');
  }
});
