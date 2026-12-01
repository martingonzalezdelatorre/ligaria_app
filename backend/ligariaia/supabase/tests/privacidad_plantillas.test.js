// Pruebas de 0020: pertenecer a una escuela no basta para ver los nombres de todos sus jugadores.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD, como } from './harness.js';

const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const U = {
  adm: id(1), org: id(2), ent1: id(3), ent2: id(4), ent3: id(5),
  alumno: id(6), tutor1: id(7), tutor3: id(8), sinEquipo: id(9),
};
const O = id(101);
const EQ = { a: id(201), b: id(202), c: id(203) };
const J = { alumno: id(301), menorA: id(302), menorB: id(303), menorC: id(304) };
const COMP = id(401), CAT = id(402), JOR = id(403), INS = { a: id(404), b: id(405) };
const ENC = id(406), PAR = id(407);
let db;

const rows = (uid, sql) => como(db, uid, async (q) => (await q(sql)).rows);
/** Equipos cuya plantilla puede leer el usuario. */
const equipos = async (uid) =>
  (await rows(uid, 'select distinct equipo_id from v_jugadores_equipo order by 1')).map((r) => r.equipo_id);
/** Nombres que ve el usuario en el partido A - B. */
const nombres = async (uid) =>
  (await rows(uid, 'select nombre_mostrado from v_jugadores_competicion order by lado')).map((r) => r.nombre_mostrado);

before(async () => {
  db = await nuevaBD();
  const users = Object.values(U).map((u, i) => `('${u}', 'u${i}@x.es')`).join(',');
  await db.exec(`
    insert into auth.users(id, email) values ${users};
    insert into organizacion(id, tipo, nombre) values ('${O}','ESCUELA','Escuela');
    insert into asignacion_rol(usuario_id, rol_id, organizacion_id)
      select v.u::uuid, r.id, '${O}' from (values
        ('${U.adm}','ADMIN_ESCUELAS'), ('${U.org}','ORGANIZADOR_LIGAS'), ('${U.ent1}','ENTRENADOR'),
        ('${U.ent2}','ENTRENADOR'), ('${U.ent3}','ENTRENADOR'), ('${U.alumno}','JUGADOR'),
        ('${U.tutor1}','TUTOR'), ('${U.tutor3}','TUTOR'), ('${U.sinEquipo}','TUTOR')
      ) v(u, c) join rol r on r.codigo = v.c;
    insert into equipo(id, organizacion_id, nombre, deporte) values
      ('${EQ.a}','${O}','A','TENIS'), ('${EQ.b}','${O}','B','TENIS'), ('${EQ.c}','${O}','C','TENIS');
    insert into jugador(id, organizacion_id, usuario_id, nombre, apellidos, fecha_nacimiento) values
      ('${J.alumno}','${O}','${U.alumno}','Ana','Pérez','2010-01-01'),
      ('${J.menorA}','${O}',null,'Leo','Gómez','2016-01-01'),
      ('${J.menorB}','${O}',null,'Eva','Ruiz','2016-01-01'),
      ('${J.menorC}','${O}',null,'Noa','Sanz','2016-01-01');
    insert into tutor_jugador(tutor_usuario_id, jugador_id) values
      ('${U.tutor1}','${J.menorA}'), ('${U.tutor3}','${J.menorC}');
    insert into equipo_miembro(equipo_id, jugador_id) values
      ('${EQ.a}','${J.alumno}'), ('${EQ.a}','${J.menorA}'), ('${EQ.b}','${J.menorB}'), ('${EQ.c}','${J.menorC}');
    insert into entrenador_equipo(equipo_id, usuario_id) values
      ('${EQ.a}','${U.ent1}'), ('${EQ.b}','${U.ent2}'), ('${EQ.c}','${U.ent3}');
    insert into competicion(id, organizacion_id, organizador_id, nombre, deporte, tipo)
      values ('${COMP}','${O}','${U.adm}','Liga','TENIS','ESCUELA');
    insert into categoria(id, competicion_id, nombre) values ('${CAT}','${COMP}','Única');
    insert into inscripcion(id, categoria_id, equipo_id, estado) values
      ('${INS.a}','${CAT}','${EQ.a}','ACEPTADA'), ('${INS.b}','${CAT}','${EQ.b}','ACEPTADA');
    insert into jornada(id, categoria_id, numero) values ('${JOR}','${CAT}',1);
    insert into encuentro(id, jornada_id, local_inscripcion_id, visitante_inscripcion_id)
      values ('${ENC}','${JOR}','${INS.a}','${INS.b}');
    insert into partido(id, encuentro_id, orden, tipo) values ('${PAR}','${ENC}',1,'INDIVIDUAL');
    insert into partido_jugador(partido_id, jugador_id, lado) values
      ('${PAR}','${J.menorA}','LOCAL'), ('${PAR}','${J.menorB}','VISITANTE');
  `);
});

test('la familia y el alumno solo leen la plantilla de su equipo', async () => {
  assert.deepEqual(await equipos(U.tutor1), [EQ.a]);
  assert.deepEqual(await equipos(U.alumno), [EQ.a]);
  assert.deepEqual(await equipos(U.tutor3), [EQ.c]);
  assert.deepEqual(await equipos(U.sinEquipo), []);
});

test('el entrenador lee su plantilla y la de los rivales de su escuela, no las demás', async () => {
  assert.deepEqual(await equipos(U.ent1), [EQ.a, EQ.b]);
  assert.deepEqual(await equipos(U.ent2), [EQ.a, EQ.b]);
  assert.deepEqual(await equipos(U.ent3), [EQ.c]);
});

test('la administración y la organización de ligas de la escuela leen todas', async () => {
  assert.deepEqual(await equipos(U.adm), [EQ.a, EQ.b, EQ.c]);
  assert.deepEqual(await equipos(U.org), [EQ.a, EQ.b, EQ.c]);
});

test('en un partido todos ven nombre e inicial del apellido (0021)', async () => {
  for (const u of Object.values(U)) {
    assert.deepEqual(await nombres(u), ['Leo G.', 'Eva R.']);
  }
});
