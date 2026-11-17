/// Edad cumplida en `ref` (borde exacto: el día del cumpleaños ya cuenta el año).
int edadEn(DateTime nacimiento, DateTime ref) {
  var edad = ref.year - nacimiento.year;
  if (ref.month < nacimiento.month ||
      (ref.month == nacimiento.month && ref.day < nacimiento.day)) {
    edad--;
  }
  return edad;
}

const edadMinimaConsentimientoPropio = 14;

/// Con 14 años o más el formulario muestra un aviso informativo (los consentimientos los firma siempre el tutor).
bool requiereAvisoMayorDe14(DateTime nacimiento, DateTime ref) =>
    edadEn(nacimiento, ref) >= edadMinimaConsentimientoPropio;
