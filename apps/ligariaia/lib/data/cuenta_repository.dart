import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';

/// Datos personales del usuario (tabla `usuario`).
class PerfilCuenta {
  const PerfilCuenta({this.nombre = '', this.telefono = ''});
  final String nombre; // nombre completo, tal como se introdujo al registrarse
  final String telefono;
}

/// Datos de la organización (escuela, ayuntamiento u organizador) a la que pertenece el usuario.
class DatosOrganizacion {
  const DatosOrganizacion({
    required this.id,
    required this.nombre,
    this.cif = '',
    this.ciudad = '',
    this.direccion = '',
    this.codigoPostal = '',
    this.provincia = '',
    this.telefono = '',
    this.emailContacto = '',
    this.web = '',
  });
  final String id,
      nombre,
      cif,
      ciudad,
      direccion,
      codigoPostal,
      provincia,
      telefono,
      emailContacto,
      web;
}

abstract class CuentaRepository {
  Future<PerfilCuenta> perfil();
  Future<void> guardarPerfil({
    required String nombre,
    required String telefono,
  });
  Future<DatosOrganizacion> organizacion(String orgId);
  Future<void> guardarOrganizacion(DatosOrganizacion d);
}

/// Implementación sobre la API .NET.
class ApiCuentaRepository implements CuentaRepository {
  ApiCuentaRepository(this._api);
  final ApiClient _api;
  static String _t(Object? v) => (v as String?) ?? '';

  @override
  Future<PerfilCuenta> perfil() async {
    final f = await _api.get('/api/mi-perfil') as Map<String, dynamic>;
    return PerfilCuenta(nombre: _t(f['nombre']), telefono: _t(f['telefono']));
  }

  @override
  Future<void> guardarPerfil({
    required String nombre,
    required String telefono,
  }) => _api.put('/api/mi-perfil', {
    'nombre': nombre.trim(),
    'telefono': telefono.trim(),
  });

  @override
  Future<DatosOrganizacion> organizacion(String orgId) async {
    final f =
        await _api.get('/api/organizaciones/$orgId') as Map<String, dynamic>;
    return DatosOrganizacion(
      id: orgId,
      nombre: _t(f['nombre']),
      cif: _t(f['cif']),
      ciudad: _t(f['ciudad']),
      direccion: _t(f['direccion']),
      codigoPostal: _t(f['codigoPostal']),
      provincia: _t(f['provincia']),
      telefono: _t(f['telefono']),
      emailContacto: _t(f['emailContacto']),
      web: _t(f['web']),
    );
  }

  @override
  Future<void> guardarOrganizacion(DatosOrganizacion d) =>
      _api.put('/api/organizaciones/${d.id}', {
        'nombre': d.nombre,
        'cif': d.cif,
        'ciudad': d.ciudad,
        'direccion': d.direccion,
        'codigoPostal': d.codigoPostal,
        'provincia': d.provincia,
        'telefono': d.telefono,
        'emailContacto': d.emailContacto,
        'web': d.web,
      });
}

final cuentaRepositoryProvider = Provider<CuentaRepository>(
  (ref) => ApiCuentaRepository(ref.watch(apiProvider)),
);
