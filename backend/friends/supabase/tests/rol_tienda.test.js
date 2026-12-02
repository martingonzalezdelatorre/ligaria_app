// ROL: cuenta TIENDA (dueño de un comercio) y su relación con el jugador que compra / reserva.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { montar, U } from './fixture.js';

let f, com1, com2, prod1, prod2, club, pista;
const manana = () => { const d = new Date(Date.now() + 36 * 3600 * 1000); d.setUTCMinutes(0, 0, 0); return d.toISOString(); };

before(async () => {
  f = await montar();
  com1 = (await f.rows(U.tienda1, 'select id from comercio where owner_id=$1', [U.tienda1]))[0].id;
  com2 = (await f.rows(U.tienda2, 'select id from comercio where owner_id=$1', [U.tienda2]))[0].id;
  prod1 = (await f.rpc(U.tienda1, "insert into producto(comercio_id, nombre, categoria, precio) values ($1, 'Pala Pro', 'Palas', 120.50) returning id", [com1])).rows[0].id;
  prod2 = (await f.rpc(U.tienda2, "insert into producto(comercio_id, nombre, precio) values ($1, 'Bote de bolas', 4.95) returning id", [com2])).rows[0].id;
  // Un club con una pista (el alta de clubs y pistas es del panel de administración / service_role).
  club = (await f.db.query("insert into comercio(nombre, tipo, owner_id) values ('Club Norte', 'CLUB', $1) returning id", [U.tienda2])).rows[0].id;
  pista = (await f.db.query("insert into pista(comercio_id, nombre, precio_hora) values ($1, 'Pista 1', 12) returning id", [club])).rows[0].id;
});

// ---------- Alta y catálogo ----------
test('al registrarse como tienda se crea el perfil TIENDA y su comercio con ella como dueña', async () => {
  const p = (await f.rows(U.tienda1, 'select tipo_cuenta, nombre from perfil where id=$1', [U.tienda1]))[0];
  assert.equal(p.tipo_cuenta, 'TIENDA');
  assert.equal(p.nombre, 'Tienda tienda1');
  const c = (await f.rows(U.tienda1, 'select tipo, nombre from comercio where owner_id=$1', [U.tienda1]))[0];
  assert.equal(c.tipo, 'TIENDA');
});

test('cualquier usuario autenticado ve el catálogo completo (comercios, productos, pistas)', async () => {
  assert.equal((await f.rows(U.ajeno, 'select 1 from comercio')).length, 3);
  assert.equal((await f.rows(U.ajeno, 'select 1 from producto')).length, 2);
  assert.equal((await f.rows(U.ajeno, 'select 1 from pista')).length, 1);
});

// ---------- Gestión de catálogo ----------
test('la tienda gestiona sus propios productos (alta, edición, baja)', async () => {
  const id = (await f.rpc(U.tienda1, "insert into producto(comercio_id, nombre, precio) values ($1, 'Grip', 3) returning id", [com1])).rows[0].id;
  assert.equal((await f.rpc(U.tienda1, "update producto set precio = 3.5, nombre='Grip XL' where id=$1", [id])).affectedRows, 1);
  assert.equal((await f.rpc(U.tienda1, 'delete from producto where id=$1', [id])).affectedRows, 1);
});

test('la tienda NO puede crear, editar ni borrar productos de otra tienda', async () => {
  await f.falla(U.tienda1, "insert into producto(comercio_id, nombre, precio) values ($1, 'Intruso', 1)", /row-level/i, [com2]);
  assert.equal((await f.rpc(U.tienda1, "update producto set precio = 0 where id=$1", [prod2])).affectedRows, 0);
  assert.equal((await f.rpc(U.tienda1, 'delete from producto where id=$1', [prod2])).affectedRows, 0);
});

test('producto: precio negativo y nombre vacío se rechazan', async () => {
  await f.falla(U.tienda1, "insert into producto(comercio_id, nombre, precio) values ($1, 'Mal', -1)", /check|violates/i, [com1]);
  await f.falla(U.tienda1, "insert into producto(comercio_id, nombre, precio) values ($1, '   ', 1)", /check|violates/i, [com1]);
});

test('la tienda edita nombre, descripción y ciudad de su comercio, pero no el dueño ni el tipo', async () => {
  await f.rpc(U.tienda1, "update comercio set nombre='Pádel Shop', descripcion='todo', ciudad='Sevilla' where id=$1", [com1]);
  assert.equal((await f.rows(U.ajeno, 'select ciudad from comercio where id=$1', [com1]))[0].ciudad, 'Sevilla');
  await f.falla(U.tienda1, 'update comercio set owner_id=$2 where id=$1', /permission denied/i, [com1, U.tienda2]);
  await f.falla(U.tienda1, "update comercio set tipo='CLUB' where id=$1", /permission denied/i, [com1]);
  assert.equal((await f.rpc(U.tienda1, "update comercio set nombre='Robada' where id=$1", [com2])).affectedRows, 0);
});

test('un JUGADOR no puede dar de alta productos ni tocar comercios', async () => {
  await f.falla(U.ajeno, "insert into producto(comercio_id, nombre, precio) values ($1, 'Falso', 1)", /row-level/i, [com1]);
  assert.equal((await f.rpc(U.ajeno, "update comercio set nombre='X' where id=$1", [com1])).affectedRows, 0);
  assert.equal((await f.rpc(U.ajeno, 'delete from producto where id=$1', [prod1])).affectedRows, 0);
});

test('nadie (ni tienda ni jugador) puede dar de alta comercios o pistas por la API', async () => {
  await f.falla(U.tienda1, "insert into comercio(nombre, tipo, owner_id) values ('Clon', 'CLUB', $1)", /permission denied/i, [U.tienda1]);
  await f.falla(U.tienda2, "insert into pista(comercio_id, nombre, precio_hora) values ($1, 'Pista X', 1)", /permission denied/i, [club]);
});

// ---------- Pedidos (jugador → tienda) ----------
let pedido;
test('el jugador solicita un producto: el precio y el nombre se toman del servidor', async () => {
  pedido = (await f.rpc(U.ajeno, "select public.solicitar_pedido($1, 2, '  para el sábado ') id", [prod1])).rows[0].id;
  const p = (await f.rows(U.ajeno, 'select producto_nombre, cantidad, precio_unitario, nota, estado, comercio_id from pedido where id=$1', [pedido]))[0];
  assert.equal(p.producto_nombre, 'Pala Pro');
  assert.equal(Number(p.precio_unitario), 120.5);
  assert.equal(p.nota, 'para el sábado');
  assert.equal(p.estado, 'PENDIENTE');
  assert.equal(p.comercio_id, com1);
});

test('pedido: cantidad 0, 100, nula o producto inexistente se rechazan', async () => {
  for (const c of [0, 100, -3]) await f.falla(U.ajeno, 'select public.solicitar_pedido($1, $2)', /cantidad/i, [prod1, c]);
  await f.falla(U.ajeno, 'select public.solicitar_pedido($1, null)', /cantidad/i, [prod1]);
  await f.falla(U.ajeno, 'select public.solicitar_pedido($1, 1)', /no existe/i, [U.ajeno]);
});

test('no se puede crear pedidos por insert directo ni falsear el precio', async () => {
  await f.falla(U.ajeno, `insert into pedido(comercio_id, producto_nombre, cantidad, precio_unitario) values ('${com1}', 'Pala', 1, 0.01)`, /permission denied/i);
});

test('el precio del pedido no cambia si la tienda sube el precio después', async () => {
  await f.rpc(U.tienda1, 'update producto set precio = 200 where id=$1', [prod1]);
  assert.equal(Number((await f.rows(U.ajeno, 'select precio_unitario from pedido where id=$1', [pedido]))[0].precio_unitario), 120.5);
});

test('el pedido es privado: otro jugador y la otra tienda no lo ven; la tienda lo recibe en su bandeja', async () => {
  assert.equal((await f.rows(U.miembro1, 'select 1 from pedido')).length, 0);
  assert.equal((await f.rows(U.tienda1, 'select 1 from pedido')).length, 0, 'la tienda no lee la tabla, usa la RPC');
  const r = await f.rows(U.tienda1, 'select id, solicitante_email, estado from public.pedidos_recibidos()');
  assert.equal(r.length, 1);
  assert.equal(r[0].solicitante_email, 'ajeno@x.es');
  assert.equal((await f.rows(U.tienda2, 'select 1 from public.pedidos_recibidos()')).length, 0);
  assert.equal((await f.rows(U.ajeno, 'select 1 from public.pedidos_recibidos()')).length, 0);
});

test('la tienda recibe una notificación de pedido nuevo; el solicitante no se notifica a sí mismo', async () => {
  const n = await f.rows(U.tienda1, "select tipo from notificacion where tipo='pedido_nuevo'");
  assert.equal(n.length, 1);
  assert.equal((await f.rows(U.ajeno, "select 1 from notificacion where tipo='pedido_nuevo'")).length, 0);
});

test('estados: la tienda ajena y otros jugadores no pueden cambiar el pedido', async () => {
  await f.falla(U.tienda2, 'select public.cambiar_estado_pedido($1, $2)', /no tienes acceso/i, [pedido, 'CONFIRMADO']);
  await f.falla(U.miembro1, 'select public.cambiar_estado_pedido($1, $2)', /no tienes acceso/i, [pedido, 'CANCELADO']);
  await f.falla(U.ajeno, 'select public.cambiar_estado_pedido($1, $2)', /no existe/i, [U.ajeno, 'CANCELADO']);
});

test('estados: el solicitante no puede confirmarse su propio pedido', async () => {
  await f.falla(U.ajeno, 'select public.cambiar_estado_pedido($1, $2)', /solo puedes cancelar/i, [pedido, 'CONFIRMADO']);
  await f.falla(U.ajeno, 'select public.cambiar_estado_pedido($1, $2)', /solo puedes cancelar/i, [pedido, 'ENTREGADO']);
});

test('estados: la tienda no puede «cancelar» ni volver a PENDIENTE; sí confirmar y entregar', async () => {
  await f.falla(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', /no v[aá]lido para la tienda/i, [pedido, 'CANCELADO']);
  await f.falla(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', /no v[aá]lido para la tienda/i, [pedido, 'PENDIENTE']);
  await f.rpc(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', [pedido, 'CONFIRMADO']);
  assert.equal((await f.rows(U.ajeno, 'select estado from pedido where id=$1', [pedido]))[0].estado, 'CONFIRMADO');
  assert.equal((await f.rows(U.ajeno, "select 1 from notificacion where tipo='pedido_estado'")).length, 1, 'el jugador es avisado');
});

test('estados: ya confirmado el jugador no puede cancelar; entregado queda cerrado', async () => {
  await f.falla(U.ajeno, 'select public.cambiar_estado_pedido($1, $2)', /solo puedes cancelar/i, [pedido, 'CANCELADO']);
  await f.rpc(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', [pedido, 'ENTREGADO']);
  await f.falla(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', /cerrado/i, [pedido, 'RECHAZADO']);
});

test('el jugador cancela un pedido pendiente y la tienda es avisada', async () => {
  const id = (await f.rpc(U.ajeno, 'select public.solicitar_pedido($1, 1) id', [prod1])).rows[0].id;
  await f.rpc(U.ajeno, 'select public.cambiar_estado_pedido($1, $2)', [id, 'CANCELADO']);
  assert.equal((await f.rows(U.tienda1, "select 1 from notificacion where tipo='pedido_cancelado'")).length, 1);
  await f.falla(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', /cerrado/i, [id, 'CONFIRMADO']);
});

test('la tienda rechaza un pedido y deja de poder gestionarlo', async () => {
  const id = (await f.rpc(U.miembro1, 'select public.solicitar_pedido($1, 3) id', [prod1])).rows[0].id;
  await f.rpc(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', [id, 'RECHAZADO']);
  await f.falla(U.tienda1, 'select public.cambiar_estado_pedido($1, $2)', /cerrado/i, [id, 'ENTREGADO']);
});

test('borrar un producto conserva el pedido histórico (nombre y precio congelados)', async () => {
  const pr = (await f.rpc(U.tienda1, "insert into producto(comercio_id, nombre, precio) values ($1, 'Efímero', 9) returning id", [com1])).rows[0].id;
  const pe = (await f.rpc(U.ajeno, 'select public.solicitar_pedido($1, 1) id', [pr])).rows[0].id;
  await f.rpc(U.tienda1, 'delete from producto where id=$1', [pr]);
  const p = (await f.rows(U.ajeno, 'select producto_nombre, producto_id from pedido where id=$1', [pe]))[0];
  assert.equal(p.producto_nombre, 'Efímero');
  assert.equal(p.producto_id, null);
});

// ---------- Reservas de pistas ----------
let reserva;
test('el jugador reserva una pista en una hora en punto futura', async () => {
  reserva = (await f.rpc(U.ajeno, 'select public.reservar_pista($1, $2) id', [pista, manana()])).rows[0].id;
  assert.ok(reserva);
});

test('reserva: hora doble, pasada, que no es en punto o pista inexistente se rechazan', async () => {
  await f.falla(U.miembro1, 'select public.reservar_pista($1, $2)', /ya est[aá] reservada/i, [pista, manana()]);
  await f.falla(U.miembro1, "select public.reservar_pista($1, date_trunc('hour', now()) - interval '3 hour')", /pasado/i, [pista]);
  const media = new Date(Date.now() + 40 * 3600 * 1000); media.setUTCMinutes(30, 0, 0);
  await f.falla(U.miembro1, 'select public.reservar_pista($1, $2)', /horas en punto/i, [pista, media.toISOString()]);
  await f.falla(U.miembro1, 'select public.reservar_pista($1, $2)', /no existe/i, [U.ajeno, manana()]);
});

test('la reserva es privada, pero la disponibilidad (pistas_ocupadas) es visible sin revelar quién reservó', async () => {
  assert.equal((await f.rows(U.miembro1, 'select 1 from reserva')).length, 0);
  const oc = await f.rows(U.miembro1, "select * from public.pistas_ocupadas($1, now(), now() + interval '3 day')", [pista]);
  assert.equal(oc.length, 1);
});

test('el dueño del club recibe aviso de la reserva nueva', async () => {
  assert.equal((await f.rows(U.tienda2, "select 1 from notificacion where tipo='reserva_nueva'")).length, 1);
});

test('no se puede insertar reservas directamente ni cancelar las de otro', async () => {
  await f.falla(U.miembro1, `insert into reserva(pista_id, usuario_id, inicio) values ('${pista}', '${U.miembro1}', now() + interval '5 day')`, /permission denied/i);
  assert.equal((await f.rpc(U.miembro1, 'delete from reserva where id=$1', [reserva])).affectedRows, 0);
});

test('el jugador cancela su reserva futura y la hora vuelve a quedar libre', async () => {
  assert.equal((await f.rpc(U.ajeno, 'delete from reserva where id=$1', [reserva])).affectedRows, 1);
  assert.equal((await f.rows(U.miembro1, "select * from public.pistas_ocupadas($1, now(), now() + interval '3 day')", [pista])).length, 0);
  assert.ok((await f.rpc(U.miembro1, 'select public.reservar_pista($1, $2) id', [pista, manana()])).rows[0].id);
});

test('una reserva pasada no se puede borrar (histórico)', async () => {
  await f.db.query("insert into reserva(pista_id, usuario_id, inicio) values ($1, $2, date_trunc('hour', now()) - interval '2 day')", [pista, U.ajeno]);
  const antes = (await f.rows(U.ajeno, 'select 1 from reserva')).length;
  await f.rpc(U.ajeno, 'delete from reserva where inicio < now()');
  assert.equal((await f.rows(U.ajeno, 'select 1 from reserva')).length, antes);
});

// ---------- Observaciones sobre el modelo de cuentas ----------
// ---------- Una cuenta TIENDA no usa las funciones de jugador (0027) ----------
const NO_TIENDA = /cuentas de tienda/i;

test('la tienda NO puede crear grupos ni unirse a ellos', async () => {
  await f.falla(U.tienda1, "select public.crear_grupo('Grupo de una tienda')", NO_TIENDA);
  const g = (await f.rpc(U.ajeno, "select public.crear_grupo('Del jugador') as id")).rows[0].id;
  const cod = (await f.rows(U.ajeno, 'select codigo_invitacion c from grupo where id=$1', [g]))[0].c;
  await f.falla(U.tienda1, 'select public.unirse_a_grupo($1)', NO_TIENDA, [cod]);
  assert.equal((await f.rows(U.tienda1, 'select 1 from grupo')).length, 0);
});

test('la tienda NO puede buscar jugadores y no aparece en la búsqueda de nadie', async () => {
  assert.equal((await f.rows(U.tienda1, 'select * from public.buscar_jugadores()')).length, 0);
  const r = await f.rows(U.ajeno, 'select id from public.buscar_jugadores()');
  assert.ok(!r.some((x) => x.id === U.tienda1 || x.id === U.tienda2));
  assert.equal((await f.rows(U.ajeno, "select 1 from public.buscar_jugadores(p_texto => 'tienda')")).length, 0);
});

test('la tienda NO puede crear amistosos, ni tener amigos, ni enviar o recibir mensajes ni WhatsApp', async () => {
  await f.falla(U.tienda1, `select public.crear_amistoso('PADEL', '{${U.tienda1}}', '{${U.ajeno}}')`, /cuentas de tienda|amigos|miembros/i);
  await f.falla(U.tienda1, 'select public.anadir_amigo($1)', /no puedes/i, [U.ajeno]);
  await f.falla(U.ajeno, 'select public.anadir_amigo($1)', /no puedes/i, [U.tienda1]);
  await f.falla(U.tienda1, "select public.enviar_mensaje($1, 'hola')", /no puedes/i, [U.ajeno]);
  await f.falla(U.ajeno, "select public.enviar_mensaje($1, 'hola')", /no puedes/i, [U.tienda1]);
  await f.rpc(U.tienda1, "update perfil set telefono='600111222', telefono_visible=true where id=$1", [U.tienda1]);
  assert.equal((await f.rows(U.ajeno, 'select public.whatsapp_de($1) t', [U.tienda1]))[0].t, null);
});

test('la tienda no puede saltarse el bloqueo escribiendo en las tablas directamente', async () => {
  await f.falla(U.tienda1, `insert into mensaje(de, para, texto) values ('${U.tienda1}', '${U.ajeno}', 'x')`, /permission denied/i);
  await f.falla(U.tienda1, `insert into grupo(nombre) values ('Directo')`, /permission denied|row-level/i);
  // Ni siquiera con permisos de tabla (service_role / mantenimiento): el trigger la protege.
  await f.db.query("insert into grupo(nombre, creado_por) values ('Ok', $1)", [U.ajeno]);
  await assert.rejects(() => f.db.query("insert into grupo(nombre, creado_por) values ('Mal', $1)", [U.tienda1]), NO_TIENDA);
});

test('el bloqueo no afecta al resto: la tienda sigue pudiendo recibir pedidos, notificaciones y ver su catálogo', async () => {
  assert.ok((await f.rows(U.tienda1, 'select 1 from producto')).length > 0);
  assert.ok((await f.rows(U.tienda1, 'select 1 from public.pedidos_recibidos()')).length > 0);
  assert.ok((await f.rows(U.tienda1, 'select 1 from notificacion')).length > 0);
});

test('OBSERVACIÓN: el dueño de la tienda ve el email del comprador (necesario para el pedido)', async () => {
  const r = await f.rows(U.tienda1, 'select solicitante_email from public.pedidos_recibidos() limit 1');
  assert.match(r[0].solicitante_email, /@/);
});
