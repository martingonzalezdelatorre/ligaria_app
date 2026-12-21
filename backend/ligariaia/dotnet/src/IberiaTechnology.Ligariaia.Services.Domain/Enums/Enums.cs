namespace IberiaTechnology.Ligariaia.Services.Domain.Enums;

public enum OrganizacionTipo { Ayuntamiento, Escuela, GrupoAmigos }
/// <summary>Plan de suscripción de una organización. Exento (valor 0, el de por defecto) = sin límite: organizaciones previas al cobro o pactadas aparte.</summary>
public enum PlanTipo { Exento, Prueba, Mensual, Anual, Fundador }
public enum DeporteTipo { Tenis, Padel }
public enum EquipoTipo { Equipo, Pareja, Individual }
public enum CompeticionTipo { Municipal, EntreEscuelas, Escuela, Amigos }
public enum CompeticionFormato { Liga, Eliminatoria, Mixto }
public enum CompeticionEstado { Borrador, InscripcionAbierta, EnCurso, Finalizada, Cancelada }
public enum InscripcionEstado { Pendiente, Aceptada, Rechazada, Retirada }
public enum InvitacionEstado { Pendiente, Aceptada, Rechazada }
public enum CompeticionVisibilidad { Publica, Privada }
public enum JornadaFase { Liga, Eliminatoria }
public enum EncuentroEstado { Programado, EnJuego, Finalizado, Aplazado, Suspendido, NoPresentado }
public enum PartidoTipo { Individual, Dobles }
public enum LadoTipo { Local, Visitante }
public enum GeneroTipo { Masculino, Femenino, Mixto }
public enum ManoTipo { Diestro, Zurdo, Ambidiestro }
