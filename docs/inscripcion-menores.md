# Inscripción de menores (escuela de tenis, España · RGPD/LOPDGDD)

Estado: implementación completa de los pasos 1-7 en la rama `feat/inscripcion-menores`. **No hay texto legal definitivo**:
todos los textos y plazos son placeholders versionados pendientes de revisión por un DPO o abogado.

## Arquitectura en una página

| Capa | Dónde | Qué hace |
|---|---|---|
| Esquema y RLS | `backend/ligariaia/supabase/migrations/0005`–`0009` | Tablas, restricciones, RLS, funciones `security definer` |
| Edge Functions | `backend/ligariaia/supabase/functions/{guardar-inscripcion,borrador-inscripcion,leer-inscripcion,derechos-alumno}` | Validar, cifrar/descifrar, filtrar por rol, registrar accesos |
| Reglas de validación | `packages/ligaria_inscripcion` (Dart) y su port en `guardar-inscripcion/validacion.ts` | Mismos códigos de incidencia en cliente y servidor; las incidencias llevan campo y código, nunca valores |
| App | `apps/ligariaia/lib/features/inscripcion` | Formulario multipaso, borradores, pantallas por rol, exportación/supresión |

Migraciones: 0005 modelo · 0006 guardado transaccional · 0007 borradores · 0008 roles · 0009 exportar/suprimir.

## Decisiones

- **Stack:** se mantiene Flutter + Supabase. Sin dependencias nuevas en la app.
- **`jugador` no se amplía** (lo ve el entrenador entero). Los datos personales van en `alumno_ficha`, `tutor_legal`, etc.
- **Cifrado de aplicación** AES-256-GCM (WebCrypto) para salud, IBAN y borradores. Clave en variables de entorno, con versión
  de clave para rotación. Las tablas `inscripcion_salud`, `inscripcion_pago` y `borrador_inscripcion` no tienen permisos para
  `authenticated` ni `anon`: solo las toca `service_role` desde las Edge Functions.
- **Campos que no se pueden buscar ni filtrar** por estar cifrados: todo el bloque de salud (contacto de emergencia, alergias,
  enfermedades, medicación, lesiones, certificado, tarjeta sanitaria, declaración de aptitud), IBAN y el contenido de los
  borradores. `nivel` y `grupo` **no** están cifrados (el entrenador los necesita).
- **Filtrado por rol en servidor:** el perfil lo decide la base de datos (`leer_inscripcion_servidor`): COMPLETO (tutor del
  alumno o administración) o ENTRENADOR (lista blanca: nombre, nivel, grupo, alergias, contacto de emergencia).
  Un `403` es igual para «no existe» y «no es tuyo».
- **Tutores:** 1-2 por alumno, exactamente un firmante principal. Un tutor existente (mismo documento) solo se enlaza si es el
  usuario actual (`TUTOR_EXISTENTE`), para no poder «adivinar» el DNI de otra familia.
- **Firma:** opción A (casilla de aceptación; se registra usuario, fecha y hora en servidor). No se guarda IP ni user-agent.
- **Consentimientos:** tabla de solo inserción (una fila por cambio; la revocación es una fila nueva) con usuario, fecha/hora y
  versión del texto. Si falta el texto vigente en `texto_legal_version`, el envío se bloquea.
- **Categoría:** se calcula en un único sitio (`app.categoria_alumno`) con la fecha de corte de `config_escuela`. Las categorías
  están vacías hasta que la escuela las defina.
- **Registro de accesos:** `registro_acceso` guarda quién, qué recurso, cuándo y acción; nunca contenido. Solo lo lee el
  superadministrador.
- **Logs:** las Edge Functions no escriben datos de la inscripción; solo devuelven códigos (`ERROR_INTERNO` para lo desconocido).
  Hay tests que lo comprueban.

### Exportación y supresión (paso 6)

- **Exportar:** tutor del alumno o administración de su escuela. JSON con todo lo guardado (salud e IBAN descifrados) e historial
  de consentimientos. En la app se muestra y se copia; no se guarda en el navegador. PDF legible: **no implementado**.
- **Suprimir:** solo administración (el tutor lo solicita a la escuela). El servidor decide el modo:
  - `ANONIMIZADO` si hay datos de pago dentro de `config_escuela.retencion_anios` o el alumno consta en partidos.
    Se borran ficha, tutores, autorizados, salud, IBAN, titular y mandato; se conserva temporada, estado, forma de pago, datos de
    factura y consentimientos (como prueba).
  - `ELIMINADO` en cualquier otro caso (borrado completo).
- **`retencion_anios` = 6 es un PLACEHOLDER.** Debe fijarlo el DPO o la asesoría fiscal.

## Justificación de campos opcionales y de salud (minimización)

Eliminados del modelo por no superar la minimización: `grupo_sanguineo`, `competiciones_resultados`, `centro_escolar`, `curso_escolar`.

A revisar por el DPO (se mantienen porque estaban en el enunciado, pero son discutibles):

| Campo | Para qué | Observación |
|---|---|---|
| `sexo` | Categorías/licencia federativa | Solo si la licencia o la competición lo exige; si no, quitarlo |
| `tarjeta_sanitaria_o_seguro` | Atención médica en urgencia | Dato de salud; valorar pedirlo solo en actividades con riesgo |
| `descuentos` (hermanos, familia numerosa, socio) | Tarifa | «Familia numerosa» exige acreditación: hoy es una casilla, **sin documento**; decidir cómo verificarlo |
| `documento_numero` de personas autorizadas | Identificar a quien recoge | Dato de un tercero; es opcional |
| `nacionalidad`, `direccion`, `documento` del alumno | Licencia / seguro | Obligatorios solo si se tramita licencia |
| `restricciones_recogida` | Custodia compartida | Puede revelar situaciones familiares; solo si hay custodia compartida |
| `experiencia_club`, `preferencia_texto` | Asignar grupo | Texto libre: riesgo de que se escriban datos innecesarios |

## Pendiente / límites conocidos

1. **Certificado médico y foto:** solo hay casilla y fecha. No hay subida de archivos (`certificado_path` y `foto_path` sin usar).
   Requiere bucket privado con acceso por rol y URLs de corta duración.
2. **Despliegue:** las Edge Functions se probaron con `node --test` (lógica pura + PGlite), **no** en Deno ni desplegadas.
3. **Secretos** a configurar en Supabase: `INSCRIPCION_CLAVE_ACTUAL` (número de versión), `INSCRIPCION_CLAVE_V1`… (32 bytes en
   base64) y `ALLOWED_ORIGIN`.
4. **Textos legales:** cargar en `texto_legal_version` los placeholders (consentimientos, `INFO_PRIMERA_CAPA`, `AVISO_14_MAS`)
   y sustituirlos por los textos revisados, versionando.
5. El superadministrador (`ADMINISTRADOR`) puede leer datos de salud de todas las escuelas (coherente con `es_admin`): valorar
   si debe restringirse.
6. En móvil, `EscuelaHome` tiene ahora 6 pestañas y puede quedar justa.
7. Descarga de la exportación como fichero (o PDF): requeriría una dependencia nueva.
8. La cuenta de usuario del alumno (`usuario`) no se toca en la supresión.

## Tests

```bash
cd backend/ligariaia/supabase/tests && npm test     # modelo, RLS, guardado, borradores, roles, exportar/suprimir
cd packages/ligaria_inscripcion && flutter test     # reglas de validación y JSON
cd apps/ligariaia && flutter analyze && flutter test
```

Cobertura frente al enunciado: obligatorios y condicionales, formatos (teléfono, email, DNI/NIE, IBAN), borde de 14 años y
categoría por fecha de corte, consentimientos (obligatorios, sin premarcar, versión/fecha/usuario), un único firmante y segundo
tutor opcional, autorización (tutor ajeno, entrenador con lista blanca comprobada sobre la respuesta del servidor), privacidad
(nada en claro en BD ni borradores, logs sin datos), exportación y supresión (anonimizado, eliminado, alumno con partidos).
Todos con datos ficticios.
