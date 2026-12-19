/// Texto legal del consentimiento de la madre, padre o tutor para el tratamiento de los datos de un
/// menor de 14 años (art. 6.1.a y 8 RGPD; art. 7 LOPDGDD).
///
/// El texto en español es el documento de referencia. Cada vez que se modifique su contenido hay que
/// subir [versionTextoConsentimiento] y [ConsentimientoTexto.Version] en el backend (DerechosModels.cs):
/// la versión aceptada queda registrada junto con la fecha del consentimiento.
library;

const versionTextoConsentimiento = '2026-12-v1';

/// Idiomas con traducción del texto. En el resto se muestra el texto en español, que es el vinculante.
const idiomasTextoConsentimiento = {'es', 'en'};

class SeccionLegal {
  const SeccionLegal(this.titulo, this.parrafos);
  final String titulo;
  final List<String> parrafos;
}

/// Datos que personalizan el texto.
class DatosConsentimiento {
  const DatosConsentimiento({
    required this.menor,
    required this.escuela,
    this.cif,
    this.direccion,
    this.email,
  });
  final String menor; // nombre completo del menor
  final String escuela; // responsable del tratamiento
  final String? cif, direccion, email;
}

String _responsable(DatosConsentimiento d, {required bool es}) {
  final partes = [
    d.escuela,
    if (d.cif != null && d.cif!.isNotEmpty) '${es ? 'CIF' : 'Tax ID'} ${d.cif}',
    if (d.direccion != null && d.direccion!.isNotEmpty) d.direccion!,
    if (d.email != null && d.email!.isNotEmpty) d.email!,
  ];
  return partes.join(' · ');
}

/// Título del documento.
String tituloConsentimiento(String idioma) => idioma == 'en'
    ? 'Parental consent for the processing of a minor\'s personal data'
    : 'Consentimiento de la madre, padre o tutor legal para el tratamiento de los datos personales de un menor';

/// Texto introductorio, antes de las secciones.
String introConsentimiento(String idioma, DatosConsentimiento d) =>
    idioma == 'en'
    ? 'In accordance with Regulation (EU) 2016/679 (GDPR) and Spanish Organic Law 3/2018 (LOPDGDD), '
          '${d.escuela} asks for the consent of the parent or legal guardian of ${d.menor} before processing '
          'the child\'s data on the Ligaria platform. Please read this document carefully.'
    : 'Conforme al Reglamento (UE) 2016/679 (RGPD) y a la Ley Orgánica 3/2018 (LOPDGDD), '
          '${d.escuela} solicita el consentimiento de la madre, padre o tutor legal de ${d.menor} antes de tratar '
          'los datos del menor en la plataforma Ligaria. Lee este documento con atención.';

/// Secciones del documento en el idioma pedido (es o en; cualquier otro, español).
List<SeccionLegal> seccionesConsentimiento(
  String idioma,
  DatosConsentimiento d,
) => idioma == 'en' ? _en(d) : _es(d);

List<SeccionLegal> _es(DatosConsentimiento d) => [
  SeccionLegal('1. Responsable del tratamiento', [
    _responsable(d, es: true),
    'Ligaria presta a la escuela la plataforma de gestión y actúa como encargada del tratamiento: '
        'trata los datos únicamente siguiendo las instrucciones de la escuela y con el contrato de encargo '
        'del artículo 28 del RGPD.',
  ]),
  SeccionLegal('2. Datos que se tratan', [
    'Del menor: nombre y apellidos, fecha de nacimiento, nivel de juego, mano dominante, equipos a los '
        'que pertenece, convocatorias, asistencia, alineaciones y resultados deportivos.',
    'De la persona que ejerce la tutela: nombre, correo electrónico y teléfono (opcional), para vincular '
        'su cuenta con la ficha del menor y comunicarse con ella.',
    'No se tratan imágenes ni vídeos del menor, datos de salud, de ubicación ni de pago. Para cualquiera '
        'de ellos se pediría un consentimiento distinto y específico.',
  ]),
  SeccionLegal('3. Finalidad', [
    'Gestionar la participación del menor en las actividades y ligas deportivas de la escuela: formar '
        'equipos, publicar el calendario y las convocatorias, registrar resultados y clasificaciones, y '
        'enviar a la familia los avisos organizativos necesarios.',
    'Los datos no se utilizarán para publicidad ni para elaborar perfiles comerciales, y no se toman '
        'decisiones automatizadas con efectos jurídicos sobre el menor.',
  ]),
  SeccionLegal('4. Base jurídica', [
    'Tu consentimiento como titular de la patria potestad o tutela (artículo 6.1.a del RGPD). Al ser el menor '
        'menor de 14 años, su consentimiento no es válido por sí solo y debe prestarlo quien ejerce su '
        'patria potestad o tutela (artículo 7 de la LOPDGDD).',
  ]),
  SeccionLegal('5. Quién puede ver los datos', [
    'Dentro de la escuela, los administradores y entrenadores con acceso al equipo del menor, y su propia '
        'familia. En las ligas compartidas con otras escuelas u organizaciones solo se muestra el nombre y '
        'la inicial del apellido, nunca la ficha completa.',
    'Los proveedores tecnológicos de alojamiento y envío de correo acceden a los datos solo como '
        'encargados del tratamiento. No se ceden datos a terceros, salvo obligación legal.',
  ]),
  SeccionLegal('6. Plazo de conservación', [
    'Mientras el menor participe en las actividades de la escuela y, después, durante los plazos legales '
        'aplicables. Cuando se solicite la supresión, la ficha se elimina o, si ya consta en equipos o '
        'partidos, se anonimiza conservando solo el resultado deportivo.',
  ]),
  SeccionLegal('7. Tus derechos', [
    'Puedes retirar este consentimiento en cualquier momento desde la ficha del menor en la aplicación, '
        'sin que ello afecte a la licitud del tratamiento anterior. Mientras no esté otorgado, la escuela '
        'puede limitar la participación del menor en las actividades que requieran sus datos.',
    'Puedes ejercer los derechos de acceso, rectificación, supresión, oposición, limitación y '
        'portabilidad ante la escuela o escribiendo a hola@ligaria.es, y descargar una copia de los datos '
        'desde Mi cuenta. Si consideras que no se han atendido, puedes reclamar ante la Agencia Española de '
        'Protección de Datos (www.aepd.es).',
  ]),
  SeccionLegal('8. Declaración', [
    'Declaro que soy la madre, el padre o el tutor legal del menor indicado, que tengo capacidad para '
        'prestar este consentimiento, que he leído y entendido la información anterior y que autorizo a '
        '${d.escuela} a tratar los datos de ${d.menor} para las finalidades descritas.',
  ]),
];

List<SeccionLegal> _en(DatosConsentimiento d) => [
  SeccionLegal('1. Data controller', [
    _responsable(d, es: false),
    'Ligaria provides the management platform to the school and acts as data processor: it processes the '
        'data only on the school\'s instructions and under a processing agreement (Article 28 GDPR).',
  ]),
  SeccionLegal('2. Data processed', [
    'About the child: full name, date of birth, playing level, dominant hand, teams, call-ups, attendance, '
        'line-ups and sporting results.',
    'About the guardian: name, e-mail address and phone number (optional), to link the account to the '
        'child\'s record and to communicate with you.',
    'No images or videos of the child, health, location or payment data are processed. A separate, '
        'specific consent would be requested for any of them.',
  ]),
  SeccionLegal('3. Purpose', [
    'To manage the child\'s participation in the school\'s sporting activities and leagues: forming teams, '
        'publishing the calendar and call-ups, recording results and standings, and sending the family '
        'the organisational notices that are necessary.',
    'The data will not be used for advertising or commercial profiling, and no automated decisions with '
        'legal effects are taken about the child.',
  ]),
  SeccionLegal('4. Legal basis', [
    'Your consent as holder of parental responsibility or guardianship (Article 6(1)(a) GDPR). As the child '
        'is under 14, their own consent is not valid on its own and must be given by the person with '
        'parental responsibility or guardianship (Article 7 LOPDGDD).',
  ]),
  SeccionLegal('5. Who can see the data', [
    'Within the school, administrators and coaches with access to the child\'s team, and the child\'s own '
        'family. In leagues shared with other schools or organisations only the first name and the initial '
        'of the surname are shown, never the full record.',
    'Hosting and e-mail providers access the data only as processors. No data is disclosed to third '
        'parties unless legally required.',
  ]),
  SeccionLegal('6. Retention', [
    'While the child takes part in the school\'s activities and, afterwards, for the applicable legal '
        'periods. On an erasure request the record is deleted or, if it already appears in teams or '
        'matches, anonymised keeping only the sporting result.',
  ]),
  SeccionLegal('7. Your rights', [
    'You may withdraw this consent at any time from the child\'s record in the app, without affecting the '
        'lawfulness of the processing carried out before. While consent is not given, the school may limit '
        'the child\'s participation in activities that require their data.',
    'You may exercise your rights of access, rectification, erasure, objection, restriction and '
        'portability with the school or by writing to hola@ligaria.es, and download a copy of the data from '
        'My account. If you believe your request was not handled, you may complain to the Spanish Data '
        'Protection Agency (www.aepd.es).',
  ]),
  SeccionLegal('8. Declaration', [
    'I declare that I am the mother, father or legal guardian of the child named above, that I have the '
        'capacity to give this consent, that I have read and understood the information above and that I '
        'authorise ${d.escuela} to process ${d.menor}\'s data for the purposes described.',
  ]),
];
