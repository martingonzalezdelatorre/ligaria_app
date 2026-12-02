// ROL: administrador de grupo (ADMIN) y creador del grupo (admin «intocable»).
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { montar, U, GANA_LOCAL } from './fixture.js';

let f;
before(async () => { f = await montar(); });

const crearLiga = (uid, grupo, extra = '') => f.rpc(uid,
  `insert into liga(grupo_id, nombre, deporte, creado_por ${extra ? ',' + extra.split('=')[0] : ''}) values ($1, 'Liga X', 'PADEL', $2 ${extra ? ',' + extra.split('=')[1] : ''}) returning id`,
  [grupo, uid]).then((r) => r.rows[0].id);
const participante = async (uid, liga, nombre, usuario) => {
  const p = (await f.rpc(uid, 'insert into participante(liga_id, nombre) values ($1, $2) returning id', [liga, nombre])).rows[0].id;
  if (usuario) await f.rpc(uid, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1, $2, $3)', [p, liga, usuario]);
  return p;
};

// ---------- Gestión del grupo ----------
test('el admin edita nombre y descripción del grupo', async () => {
  await f.rpc(U.admin2, "update grupo set nombre='Pádel Pro', descripcion='nueva' where id = $1", [f.g]);
  assert.equal((await f.rows(U.miembro1, 'select nombre from grupo where id=$1', [f.g]))[0].nombre, 'Pádel Pro');
});

test('el admin NO puede cambiar el código directamente, ni el creador, ni el id del grupo', async () => {
  await f.falla(U.admin2, "update grupo set codigo_invitacion='HACK' where id = $1", /permission denied/i, [f.g]);
  await f.falla(U.admin2, "update grupo set creado_por = $2 where id = $1", /permission denied/i, [f.g, U.admin2]);
});

test('nombre de grupo inválido al editar se rechaza', async () => {
  await f.falla(U.admin2, "update grupo set nombre='x' where id = $1", /check|violates/i, [f.g]);
});

test('regenerar código: el viejo deja de valer y el nuevo sirve', async () => {
  const viejo = f.codigo;
  const nuevo = (await f.rpc(U.admin2, 'select public.regenerar_codigo($1) c', [f.g])).rows[0].c;
  assert.notEqual(nuevo, viejo);
  assert.match(nuevo, /^[0-9A-F]{10}$/);
  await f.falla(U.ajeno, 'select public.unirse_a_grupo($1)', /no v[aá]lido/i, [viejo]);
  await f.rpc(U.ajeno, 'select public.unirse_a_grupo($1)', [nuevo]);
  await f.rpc(U.ajeno, 'select public.salir_de_grupo($1)', [f.g]);
});

test('el admin promueve y degrada miembros', async () => {
  await f.rpc(U.admin2, "update grupo_miembro set rol='ADMIN' where grupo_id=$1 and usuario_id=$2", [f.g, U.miembro2]);
  assert.equal((await f.rows(U.creador, 'select rol from grupo_miembro where grupo_id=$1 and usuario_id=$2', [f.g, U.miembro2]))[0].rol, 'ADMIN');
  await f.rpc(U.admin2, "update grupo_miembro set rol='MIEMBRO' where grupo_id=$1 and usuario_id=$2", [f.g, U.miembro2]);
  assert.equal((await f.rows(U.creador, 'select rol from grupo_miembro where grupo_id=$1 and usuario_id=$2', [f.g, U.miembro2]))[0].rol, 'MIEMBRO');
});

test('el admin no puede mover a un miembro a otro grupo ni cambiar el usuario', async () => {
  await f.falla(U.admin2, 'update grupo_miembro set grupo_id=$2 where grupo_id=$1 and usuario_id=$3', /permission denied/i, [f.g, f.g2, U.miembro1]);
});

test('el admin añade a un amigo (contacto) al grupo; a un no-amigo, no', async () => {
  const gid = (await f.rpc(U.admin2, "select public.crear_grupo('Amigos de admin2') as id")).rows[0].id;
  const cod = (await f.rows(U.admin2, 'select codigo_invitacion c from grupo where id=$1', [gid]))[0].c;
  await f.rpc(U.ajeno, 'select public.unirse_a_grupo($1)', [cod]); // admin2 invita → contacto
  await f.rpc(U.admin2, 'select public.anadir_contacto_a_grupo($1, $2)', [f.g, U.ajeno]);
  assert.equal((await f.rows(U.ajeno, 'select 1 from grupo_miembro where grupo_id=$1', [f.g])).length > 0, true);
  await f.falla(U.admin2, 'select public.anadir_contacto_a_grupo($1, $2)', /no est[aá] entre tus amigos/i, [f.g, U.tienda1]);
  await f.rpc(U.ajeno, 'select public.salir_de_grupo($1)', [f.g]);
});

test('el admin expulsa a un miembro', async () => {
  const gid = (await f.rpc(U.admin2, "select public.crear_grupo('Expulsiones') as id")).rows[0].id;
  const cod = (await f.rows(U.admin2, 'select codigo_invitacion c from grupo where id=$1', [gid]))[0].c;
  await f.rpc(U.ajeno, 'select public.unirse_a_grupo($1)', [cod]);
  const r = await f.rpc(U.admin2, 'delete from grupo_miembro where grupo_id=$1 and usuario_id=$2', [gid, U.ajeno]);
  assert.equal(r.affectedRows, 1);
  assert.equal((await f.rows(U.ajeno, 'select 1 from grupo where id=$1', [gid])).length, 0);
});

// ---------- Ligas ----------
test('el admin crea una liga; con otro «creado_por» o en un grupo ajeno, no', async () => {
  const id = await crearLiga(U.admin2, f.g);
  assert.ok(id);
  await f.falla(U.admin2, "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Falsa', 'PADEL', $2)", /row-level/i, [f.g, U.creador]);
  await f.falla(U.admin2, "insert into liga(grupo_id, nombre, deporte, creado_por) values ($1, 'Ajena', 'PADEL', $2)", /row-level/i, [f.g2, U.admin2]);
});

test('liga: nombre corto, sets fuera de rango y fechas incoherentes se rechazan', async () => {
  const mal = (cols, vals) => f.falla(U.admin2, `insert into liga(grupo_id, deporte, creado_por, ${cols}) values ($1, 'PADEL', $2, ${vals})`, /check|violates/i, [f.g, U.admin2]);
  await mal('nombre', "'x'");
  await mal('nombre, sets_para_ganar', "'Liga ok', 5");
  await mal('nombre, fecha_inicio, fecha_fin', "'Liga ok', '2026-05-02', '2026-05-01'");
});

test('calendario todos contra todos: 4 participantes → 6 partidos; impar → n(n-1)/2', async () => {
  const liga = await crearLiga(U.admin2, f.g);
  for (const [n, u] of [['A', U.creador], ['B', U.admin2], ['C', U.miembro1], ['D', U.miembro2]]) await participante(U.admin2, liga, n, u);
  const total = (await f.rpc(U.admin2, 'select public.generar_calendario($1) n', [liga])).rows[0].n;
  assert.equal(total, 6);
  assert.equal((await f.rows(U.admin2, 'select estado from liga where id=$1', [liga]))[0].estado, 'EN_CURSO');
  const liga3 = await crearLiga(U.admin2, f.g);
  for (const [n, u] of [['A', U.creador], ['B', U.admin2], ['C', U.miembro1]]) await participante(U.admin2, liga3, n, u);
  assert.equal((await f.rpc(U.admin2, 'select public.generar_calendario($1) n', [liga3])).rows[0].n, 3);
});

test('calendario: nadie juega contra sí mismo ni repite emparejamiento', async () => {
  const liga = (await f.rows(U.admin2, "select id from liga where estado='EN_CURSO' limit 1"))[0].id;
  const ps = await f.rows(U.admin2, 'select local_id l, visitante_id v from partido where liga_id=$1', [liga]);
  const pares = new Set(ps.map((p) => [p.l, p.v].sort().join('|')));
  assert.equal(pares.size, ps.length);
  assert.ok(ps.every((p) => p.l !== p.v));
});

test('calendario: con menos de 2 participantes o participantes incompletos falla; no se regenera', async () => {
  const sola = await crearLiga(U.admin2, f.g);
  await participante(U.admin2, sola, 'Solo', U.creador);
  await f.falla(U.admin2, 'select public.generar_calendario($1)', /al menos 2/i, [sola]);
  const incompleta = await crearLiga(U.admin2, f.g);
  await participante(U.admin2, incompleta, 'A', U.creador);
  await participante(U.admin2, incompleta, 'Sin jugador', null);
  await f.falla(U.admin2, 'select public.generar_calendario($1)', /completos/i, [incompleta]);
  const en = (await f.rows(U.admin2, "select id from liga where estado='EN_CURSO' limit 1"))[0].id;
  await f.falla(U.admin2, 'select public.generar_calendario($1)', /en marcha/i, [en]);
});

test('jugadores de liga: solo miembros del grupo, uno por participante en individual y una vez por liga', async () => {
  const liga = await crearLiga(U.admin2, f.g);
  const p = await participante(U.admin2, liga, 'P1', U.creador);
  await f.falla(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1,$2,$3)', /completo/i, [p, liga, U.miembro1]);
  const q = (await f.rpc(U.admin2, 'insert into participante(liga_id, nombre) values ($1, $2) returning id', [liga, 'P2'])).rows[0].id;
  await f.falla(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1,$2,$3)', /no pertenece al grupo/i, [q, liga, U.ajeno]);
  await f.falla(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1,$2,$3)', /duplicate|unique/i, [q, liga, U.creador]);
});

test('liga en marcha: no se pueden cambiar participantes', async () => {
  const en = (await f.rows(U.admin2, "select id from liga where estado='EN_CURSO' limit 1"))[0].id;
  const p = (await f.rows(U.admin2, 'select id from participante where liga_id=$1 limit 1', [en]))[0].id;
  await f.falla(U.admin2, 'insert into participante_jugador(participante_id, liga_id, usuario_id) values ($1,$2,$3)', /ha empezado|completo|duplicate/i, [p, en, U.ajeno]);
});

test('el admin registra resultados de cualquier partido y la clasificación suma puntos', async () => {
  const liga = (await f.rows(U.admin2, "select id from liga where estado='EN_CURSO' order by created_at limit 1"))[0].id;
  const partidos = await f.rows(U.admin2, 'select id, local_id from partido where liga_id=$1 order by ronda, id', [liga]);
  for (const pa of partidos) {
    const g = (await f.rpc(U.admin2, 'select public.registrar_resultado($1, $2::jsonb) g', [pa.id, GANA_LOCAL])).rows[0].g;
    assert.equal(g, 'LOCAL');
  }
  const clas = await f.rows(U.miembro1, 'select puntos, pj, pg, pp from clasificacion where liga_id=$1', [liga]);
  const totalPuntos = clas.reduce((a, c) => a + Number(c.puntos), 0);
  assert.equal(totalPuntos, partidos.length * 3);
  assert.equal(clas.reduce((a, c) => a + Number(c.pj), 0), partidos.length * 2);
});

test('registrar resultado: liga que no está en curso, set repetido o fuera de rango fallan', async () => {
  const borrador = await crearLiga(U.admin2, f.g);
  const a = await participante(U.admin2, borrador, 'A', U.creador);
  const b = await participante(U.admin2, borrador, 'B', U.miembro1);
  const pa = (await f.rpc(U.admin2, 'insert into partido(liga_id, local_id, visitante_id) values ($1,$2,$3) returning id', [borrador, a, b])).rows[0].id;
  await f.falla(U.admin2, 'select public.registrar_resultado($1, $2::jsonb)', /no est[aá] en curso/i, [pa, GANA_LOCAL]);
  const en = (await f.rows(U.admin2, "select id from liga where estado='EN_CURSO' order by created_at desc limit 1"))[0].id;
  const pj = (await f.rows(U.admin2, "select id from partido where liga_id=$1 and estado <> 'JUGADO' limit 1", [en]));
  if (pj.length) {
    await f.falla(U.admin2, 'select public.registrar_resultado($1, $2::jsonb)', /set|sets/i, [pj[0].id, '[{"local":100,"visitante":3},{"local":6,"visitante":4}]']);
  }
});

test('el admin borra una liga y sus partidos desaparecen (cascada)', async () => {
  const liga = await crearLiga(U.admin2, f.g);
  const a = await participante(U.admin2, liga, 'A', U.creador);
  const b = await participante(U.admin2, liga, 'B', U.miembro1);
  await f.rpc(U.admin2, 'insert into partido(liga_id, local_id, visitante_id) values ($1,$2,$3)', [liga, a, b]);
  assert.equal((await f.rpc(U.admin2, 'delete from liga where id=$1', [liga])).affectedRows, 1);
  assert.equal((await f.rows(U.admin2, 'select 1 from partido where liga_id=$1', [liga])).length, 0);
});

// ---------- Aislamiento entre grupos ----------
test('un admin no tiene ningún poder sobre un grupo ajeno', async () => {
  assert.equal((await f.rpc(U.admin2, "update grupo set nombre='Tomado' where id=$1", [f.g2])).affectedRows, 0);
  assert.equal((await f.rpc(U.admin2, 'delete from grupo where id=$1', [f.g2])).affectedRows, 0);
  await f.falla(U.admin2, 'select public.regenerar_codigo($1)', /administrador/i, [f.g2]);
  assert.equal((await f.rpc(U.admin2, 'delete from grupo_miembro where grupo_id=$1', [f.g2])).affectedRows, 0);
  await f.falla(U.admin2, 'select public.anadir_contacto_a_grupo($1,$2)', /administrador/i, [f.g2, U.ajeno]);
  assert.equal((await f.rows(U.admin2, 'select 1 from grupo where id=$1', [f.g2])).length, 0);
});

// ---------- Creador intocable ----------
test('CREADOR: ni otro admin ni él mismo pueden quitarle el rol de administrador', async () => {
  await f.falla(U.admin2, "update grupo_miembro set rol='MIEMBRO' where grupo_id=$1 and usuario_id=$2", /creador|siempre/i, [f.g, U.creador]);
  await f.falla(U.creador, "update grupo_miembro set rol='MIEMBRO' where grupo_id=$1 and usuario_id=$2", /creador|siempre/i, [f.g, U.creador]);
});

test('CREADOR: otro admin no puede expulsarlo', async () => {
  await f.falla(U.admin2, 'delete from grupo_miembro where grupo_id=$1 and usuario_id=$2', /no puede ser expulsado/i, [f.g, U.creador]);
});

test('CREADOR: el creador sí puede expulsar a otro admin (no creador)', async () => {
  assert.equal((await f.rpc(U.creador, 'delete from grupo_miembro where grupo_id=$1 and usuario_id=$2', [f.g, U.admin2])).affectedRows, 1);
  // se reincorpora para el resto de pruebas
  const cod = (await f.rows(U.creador, 'select codigo_invitacion c from grupo where id=$1', [f.g]))[0].c;
  await f.rpc(U.admin2, 'select public.unirse_a_grupo($1)', [cod]);
  await f.rpc(U.creador, "update grupo_miembro set rol='ADMIN' where grupo_id=$1 and usuario_id=$2", [f.g, U.admin2]);
});

test('ÚLTIMO ADMIN: el único admin del grupo no puede salir ni degradarse', async () => {
  // g2: otroAdmin es el creador y único admin
  await f.falla(U.otroAdmin, 'select public.salir_de_grupo($1)', /al menos un administrador/i, [f.g2]);
  await f.falla(U.otroAdmin, "update grupo_miembro set rol='MIEMBRO' where grupo_id=$1 and usuario_id=$2", /administrador|creador/i, [f.g2, U.otroAdmin]);
});

test('el creador puede salir si queda otro administrador', async () => {
  const gid = (await f.rpc(U.creador, "select public.crear_grupo('Relevo') as id")).rows[0].id;
  const cod = (await f.rows(U.creador, 'select codigo_invitacion c from grupo where id=$1', [gid]))[0].c;
  await f.rpc(U.miembro1, 'select public.unirse_a_grupo($1)', [cod]);
  await f.rpc(U.creador, "update grupo_miembro set rol='ADMIN' where grupo_id=$1 and usuario_id=$2", [gid, U.miembro1]);
  await f.rpc(U.creador, 'select public.salir_de_grupo($1)', [gid]);
  assert.equal((await f.rows(U.miembro1, 'select 1 from grupo where id=$1', [gid])).length, 1);
  assert.equal((await f.rows(U.creador, 'select 1 from grupo where id=$1', [gid])).length, 0);
});

test('el admin elimina el grupo completo y todo su contenido desaparece', async () => {
  const gid = (await f.rpc(U.admin2, "select public.crear_grupo('Efímero') as id")).rows[0].id;
  const liga = await crearLiga(U.admin2, gid);
  await participante(U.admin2, liga, 'A', U.admin2);
  assert.equal((await f.rpc(U.admin2, 'delete from grupo where id=$1', [gid])).affectedRows, 1);
  const n = (await f.db.query('select (select count(*) from liga where grupo_id=$1) + (select count(*) from participante where liga_id=$2) as n', [gid, liga])).rows[0].n;
  assert.equal(Number(n), 0);
});

test('SOLO EL CREADOR elimina el grupo: un admin que no lo creó no puede', async () => {
  const gid = (await f.rpc(U.creador, "select public.crear_grupo('Del creador') as id")).rows[0].id;
  const cod = (await f.rows(U.creador, 'select codigo_invitacion c from grupo where id=$1', [gid]))[0].c;
  await f.rpc(U.admin2, 'select public.unirse_a_grupo($1)', [cod]);
  await f.rpc(U.creador, "update grupo_miembro set rol='ADMIN' where grupo_id=$1 and usuario_id=$2", [gid, U.admin2]);
  assert.equal((await f.rpc(U.admin2, 'delete from grupo where id=$1', [gid])).affectedRows, 0);
  assert.equal((await f.rows(U.creador, 'select 1 from grupo where id=$1', [gid])).length, 1);
  // Un miembro normal tampoco, y otro grupo ajeno menos aún.
  assert.equal((await f.rpc(U.miembro1, 'delete from grupo where id=$1', [f.g])).affectedRows, 0);
  assert.equal((await f.rpc(U.creador, 'delete from grupo where id=$1', [f.g2])).affectedRows, 0);
  // El creador sí.
  assert.equal((await f.rpc(U.creador, 'delete from grupo where id=$1', [gid])).affectedRows, 1);
});

test('el creador, aunque ya no sea administrador activo del grupo por haber salido, no lo elimina a escondidas', async () => {
  const gid = (await f.rpc(U.creador, "select public.crear_grupo('Relevo2') as id")).rows[0].id;
  const cod = (await f.rows(U.creador, 'select codigo_invitacion c from grupo where id=$1', [gid]))[0].c;
  await f.rpc(U.admin2, 'select public.unirse_a_grupo($1)', [cod]);
  await f.rpc(U.creador, "update grupo_miembro set rol='ADMIN' where grupo_id=$1 and usuario_id=$2", [gid, U.admin2]);
  await f.rpc(U.creador, 'select public.salir_de_grupo($1)', [gid]);
  // Fuera del grupo ya no puede ni verlo, así que tampoco borrarlo; el admin restante tampoco (no es el creador).
  assert.equal((await f.rpc(U.creador, 'delete from grupo where id=$1', [gid])).affectedRows, 0);
  assert.equal((await f.rpc(U.admin2, 'delete from grupo where id=$1', [gid])).affectedRows, 0);
});
