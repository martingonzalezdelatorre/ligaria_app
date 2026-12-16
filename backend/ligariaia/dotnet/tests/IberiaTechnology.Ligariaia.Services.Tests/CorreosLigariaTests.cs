using System.Text.RegularExpressions;
using IberiaTechnology.Ligariaia.Services.Domain.Entities;
using IberiaTechnology.Ligariaia.Services.Infraestructure.Security;
using Xunit;

namespace IberiaTechnology.Ligariaia.Services.Tests;

/// <summary>Los correos HTML se componen con todos los marcadores resueltos, los valores escapados y sin cabeceras inyectables.</summary>
public class CorreosLigariaTests
{
    private static Usuario U(string? nombre = "Ana") => new() { Id = Guid.NewGuid(), Email = "ana@ejemplo.es", Nombre = nombre };

    private static void SinMarcadoresNiDocumentacion(string html)
    {
        Assert.DoesNotContain("{{", html);
        Assert.DoesNotContain("Variables:", html);                 // el comentario de cabecera no viaja en el correo
        Assert.Contains("<!--[if mso]>", html);                    // pero los condicionales de Outlook sí
        Assert.Contains("<!--<![endif]-->", html);
    }

    [Fact]
    public void Recuperacion_usa_el_enlace_escapado_y_conserva_el_texto_plano()
    {
        const string enlace = "https://app.ejemplo.es/restablecer?email=ana%40ejemplo.es&token=t0k-3n";
        var c = CorreosLigaria.RecuperarContrasena(U(), enlace, estricto: true);

        SinMarcadoresNiDocumentacion(c.Html);
        Assert.Contains("href=\"https://app.ejemplo.es/restablecer?email=ana%40ejemplo.es&amp;token=t0k-3n\"", c.Html);
        Assert.Contains("caduca en 1 hora", c.Html);
        Assert.Contains(enlace, c.Texto);                          // el texto plano lleva la URL tal cual
        Assert.Equal("Restablece tu contraseña", c.Asunto);
    }

    [Fact]
    public void Invitacion_escapa_el_nombre_de_la_escuela_y_el_asunto_no_admite_saltos_de_linea()
    {
        var c = CorreosLigaria.Invitacion("nuevo@ejemplo.es", "Escuela <b>Norte</b> & Co\r\nBcc: x@y.es", "entrenador/a", "https://e.es/#registro", estricto: true);

        SinMarcadoresNiDocumentacion(c.Html);
        Assert.Contains("Escuela &lt;b&gt;Norte&lt;/b&gt; &amp; Co", c.Html);
        Assert.DoesNotContain("<b>Norte</b>", c.Html);
        Assert.Contains("entrenador/a", c.Html);
        Assert.DoesNotContain('\n', c.Asunto);
        Assert.DoesNotContain('\r', c.Asunto);
    }

    [Theory]
    [InlineData("Marta", "Hola Marta,")]
    [InlineData(null, "Hola,")]
    [InlineData("  ", "Hola,")]
    public void Familia_lista_cada_hijo_escapado_y_saluda_con_o_sin_nombre(string? nombre, string saludo)
    {
        var c = CorreosLigaria.InvitacionFamilia("madre@ejemplo.es", nombre, "Escuela Sur", ["Lucía Pérez", "Pau <i>X</i>"], "https://e.es/familias?token=1", estricto: true);

        SinMarcadoresNiDocumentacion(c.Html);
        Assert.Equal(2, Regex.Matches(c.Html, "<li ").Count);
        Assert.Contains("Lucía Pérez", c.Html);
        Assert.Contains("Pau &lt;i&gt;X&lt;/i&gt;", c.Html);
        Assert.Contains(saludo, c.Html);
    }

    [Fact]
    public void Sin_modo_estricto_un_marcador_sin_valor_queda_vacio_y_no_falla()
    {
        var html = PlantillasCorreo.Renderizar(PlantillasCorreo.Invitacion, new Dictionary<string, string> { ["Email"] = "a@b.es" });
        Assert.DoesNotContain("{{", html);
        Assert.Throws<InvalidOperationException>(() =>
            PlantillasCorreo.Renderizar(PlantillasCorreo.Invitacion, new Dictionary<string, string> { ["Email"] = "a@b.es" }, estricto: true));
    }

    [Fact]
    public void El_mensaje_es_multipart_con_texto_plano_y_html()
    {
        var c = CorreosLigaria.RecuperarContrasena(U(), "https://e.es/r?token=1", estricto: true);
        using var msg = c.ParaEnviar("no-reply@ejemplo.es", "ana@ejemplo.es");

        Assert.False(msg.IsBodyHtml);
        Assert.Equal(c.Texto, msg.Body);
        var vista = Assert.Single(msg.AlternateViews);
        Assert.Equal("text/html", vista.ContentType.MediaType);
    }
}
