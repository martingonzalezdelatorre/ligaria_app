using System.Net;
using System.Net.Mail;
using System.Net.Mime;
using System.Text;
using System.Text.RegularExpressions;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;

namespace IberiaTechnology.Ligariaia.Services.Infraestructure.Security;

/// <summary>Un correo ya compuesto: asunto, texto plano (alternativa para clientes sin HTML) y HTML.</summary>
public sealed record CorreoCompuesto(string Asunto, string Texto, string Html)
{
    /// <summary>Mensaje multipart/alternative: texto plano + HTML.</summary>
    public MailMessage ParaEnviar(string from, string to)
    {
        var msg = new MailMessage(from, to)
        {
            Subject = Asunto, SubjectEncoding = Encoding.UTF8,
            Body = Texto, BodyEncoding = Encoding.UTF8, IsBodyHtml = false,
        };
        msg.AlternateViews.Add(AlternateView.CreateAlternateViewFromString(Html, Encoding.UTF8, MediaTypeNames.Text.Html));
        return msg;
    }
}

/// <summary>
/// Plantillas HTML de correo (recursos incrustados de <c>EmailTemplates/*.html</c>). Los marcadores son <c>{{ .Clave }}</c>
/// (mismo formato que las plantillas de Supabase Auth). Los valores se escapan como HTML, salvo las claves que acaban
/// en <c>Html</c>, que el llamador entrega ya escapadas.
/// </summary>
public static partial class PlantillasCorreo
{
    public const string RecuperarContrasena = "recuperar-contrasena", Invitacion = "invitacion", InvitacionFamilia = "invitacion-familia", Bienvenida = "bienvenida";

    [GeneratedRegex(@"\{\{\s*\.([A-Za-z][A-Za-z0-9.]*)\s*\}\}")]
    private static partial Regex Marcador();

    // Solo comentarios «de documentación» (empiezan por espacio o salto de línea). Los condicionales de Outlook
    // (<!--[if mso]> … <![endif]-->, <!--[if !mso]><!--> … <!--<![endif]-->) no empiezan así y se conservan.
    [GeneratedRegex(@"<!--\s[\s\S]*?-->")]
    private static partial Regex Comentario();

    /// <param name="estricto">Si un marcador no tiene valor, lanza error (para los tests). En producción queda vacío:
    /// nunca debe fallar el envío por esto, porque delataría qué cuentas existen.</param>
    public static string Renderizar(string plantilla, IReadOnlyDictionary<string, string> valores, bool estricto = false)
    {
        var html = Comentario().Replace(Cargar(plantilla), "");
        return Marcador().Replace(html, m =>
        {
            var clave = m.Groups[1].Value;
            if (!valores.TryGetValue(clave, out var v))
            {
                if (estricto) throw new InvalidOperationException($"La plantilla «{plantilla}» usa {{{{ .{clave} }}}} y no se ha facilitado ese valor.");
                return "";
            }
            return clave.EndsWith("Html", StringComparison.Ordinal) ? v : Escapar(v);
        });
    }

    /// <summary>Escapa solo los caracteres con significado en HTML; deja las tildes tal cual (el correo va en UTF-8).</summary>
    public static string Escapar(string s) => s.Replace("&", "&amp;").Replace("<", "&lt;").Replace(">", "&gt;").Replace("\"", "&quot;").Replace("'", "&#39;");

    private static string Cargar(string plantilla)
    {
        var nombre = $"EmailTemplates.{plantilla}.html";
        using var s = typeof(PlantillasCorreo).Assembly.GetManifestResourceStream(nombre)
                      ?? throw new InvalidOperationException($"Falta el recurso incrustado {nombre}.");
        using var r = new StreamReader(s, Encoding.UTF8);
        return r.ReadToEnd();
    }
}

/// <summary>Composición de cada correo (asunto, texto plano y HTML). Sin envío: se prueba sin SMTP.</summary>
public static class CorreosLigaria
{
    private static string Linea(string s) => s.ReplaceLineEndings(" ").Trim(); // el asunto no admite saltos de línea

    public static CorreoCompuesto RecuperarContrasena(Usuario usuario, string enlace, bool estricto = false) => new(
        "Restablece tu contraseña",
        $"Hola{(string.IsNullOrWhiteSpace(usuario.Nombre) ? "" : " " + usuario.Nombre)},\n\nPara elegir una contraseña nueva abre este enlace (caduca en 1 hora):\n{enlace}\n\nSi no lo has pedido tú, ignora este mensaje.",
        PlantillasCorreo.Renderizar(PlantillasCorreo.RecuperarContrasena,
            new Dictionary<string, string> { ["Email"] = usuario.Email, ["ConfirmationURL"] = enlace }, estricto));

    public static CorreoCompuesto Bienvenida(string email, string? nombre, string entidad, string enlace, bool estricto = false)
    {
        var saludo = string.IsNullOrWhiteSpace(nombre) ? "Hola" : $"Hola {nombre.Trim()}";
        return new(
            Linea($"Bienvenido a Ligaria: {entidad} ya está registrada"),
            $"{saludo}:\n\n{entidad} ya está dada de alta en Ligaria.\n\nEntra con este correo ({email}) y tu contraseña:\n{enlace}\n",
            PlantillasCorreo.Renderizar(PlantillasCorreo.Bienvenida, new Dictionary<string, string>
            {
                ["Email"] = email, ["ConfirmationURL"] = enlace, ["Data.organizacion"] = entidad, ["Data.saludo"] = saludo,
            }, estricto));
    }

    public static CorreoCompuesto Invitacion(string email, string escuela, string descripcion, string enlace, bool estricto = false) => new(
        Linea($"{escuela} te invita a Ligaria"),
        $"Hola:\n\n{escuela} te ha invitado a Ligaria como {descripcion}.\n\n"
        + $"Crea tu cuenta con este mismo correo desde este enlace personal (no lo compartas):\n{enlace}\n\n"
        + "La invitación es válida durante 30 días.\n"
        + "Si ya tienes cuenta con este correo, no necesitas hacer nada: la invitación ya está en ella.\n",
        PlantillasCorreo.Renderizar(PlantillasCorreo.Invitacion, new Dictionary<string, string>
        {
            ["Email"] = email, ["ConfirmationURL"] = enlace, ["Data.organizacion"] = escuela, ["Data.rol"] = descripcion,
        }, estricto));

    public static CorreoCompuesto InvitacionFamilia(string email, string? nombre, string escuela, IReadOnlyList<string> hijos, string enlace, bool estricto = false)
    {
        var saludo = string.IsNullOrWhiteSpace(nombre) ? "Hola," : $"Hola {nombre.Trim()},";
        return new(
            Linea($"{escuela} te invita a Ligaria"),
            $"{saludo.TrimEnd(',')}:\n\n{escuela} te ha dado de alta como madre, padre o tutor de:\n"
            + string.Join("\n", hijos.Select(h => $"  - {h}"))
            + $"\n\nCrea tu cuenta con este mismo correo y quedarán asociados a ella:\n{enlace}\n\nLa invitación es válida durante 30 días.\n",
            PlantillasCorreo.Renderizar(PlantillasCorreo.InvitacionFamilia, new Dictionary<string, string>
            {
                ["Email"] = email, ["ConfirmationURL"] = enlace, ["Data.organizacion"] = escuela, ["Data.saludo"] = saludo,
                ["Data.hijosHtml"] = string.Concat(hijos.Select(h => $"<li style=\"margin:0 0 4px 0;\">{PlantillasCorreo.Escapar(h)}</li>")),
            }, estricto));
    }
}
