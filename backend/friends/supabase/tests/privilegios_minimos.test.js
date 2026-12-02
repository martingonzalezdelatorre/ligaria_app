// La migración 0026 debe dejar EXACTAMENTE los mismos privilegios para anon/authenticated tanto si el
// proyecto concede privilegios por defecto (Supabase) como si no, y no quitar nada de lo que la app usa.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { nuevaBD } from './harness.js';

const consulta = `
  select 'tabla' tipo, table_name::text objeto, grantee::text, privilege_type::text priv
    from information_schema.role_table_grants
   where table_schema = 'public' and grantee in ('anon', 'authenticated')
  union all
  select 'columna', table_name || '.' || column_name, grantee, privilege_type
    from information_schema.column_privileges
   where table_schema = 'public' and grantee in ('anon', 'authenticated')
     and privilege_type in ('INSERT', 'UPDATE')
  order by 1, 2, 3, 4`;
const foto = async (opc) => (await (await nuevaBD(opc)).query(consulta)).rows.map((r) => `${r.tipo} ${r.objeto} ${r.grantee} ${r.priv}`);

test('con y sin privilegios por defecto de Supabase quedan los mismos privilegios', async () => {
  const estricta = await foto();
  const supabase = await foto({ privilegiosSupabase: true });
  assert.deepEqual(supabase, estricta);
});

test('anon no conserva ningún privilegio de tabla y authenticated no tiene INSERT/UPDATE de tabla sobre tablas sensibles', async () => {
  const filas = await foto({ privilegiosSupabase: true });
  assert.equal(filas.filter((x) => x.endsWith(' anon') || / anon [A-Z]+$/.test(x)).length, 0);
  for (const t of ['perfil', 'grupo', 'grupo_miembro', 'mensaje', 'pedido', 'notificacion', 'comercio', 'amistoso']) {
    assert.ok(!filas.includes(`tabla ${t} authenticated UPDATE`), `${t} no debe tener UPDATE de tabla`);
    assert.ok(!filas.includes(`tabla ${t} authenticated INSERT`), `${t} no debe tener INSERT de tabla`);
  }
});

test('los privilegios que usa la app siguen concedidos', async () => {
  const f = await foto({ privilegiosSupabase: true });
  for (const esperado of [
    'tabla perfil authenticated SELECT', 'tabla grupo authenticated DELETE', 'tabla liga authenticated INSERT',
    'columna partido.fecha_hora authenticated UPDATE', 'tabla producto authenticated INSERT', 'tabla reserva authenticated DELETE',
    'tabla notificacion_preferencia authenticated INSERT', 'tabla v_confirmaciones authenticated SELECT'
  ]) assert.ok(f.includes(esperado), `falta: ${esperado}`);
  assert.ok(!f.includes('columna perfil.tipo_cuenta authenticated UPDATE'));
  assert.ok(f.includes('columna perfil.buscable authenticated UPDATE'));
});
