# Librerías locales del panel

Todo se sirve desde aquí, **sin CDN**: el panel tiene que funcionar en un salón sin internet.
Cada librería conserva su licencia junto a sus archivos.

| Carpeta | Qué es | Versión | Licencia | De dónde salió |
|---|---|---|---|---|
| `bootstrap/` | Bootstrap (estilos y componentes) | 5.3.3 | MIT | Plantilla de ASP.NET Core |
| `jquery/`, `jquery-validation*/` | Validación de formularios | — | MIT | Plantilla de ASP.NET Core |
| `htmx/` | htmx | 2.0.11 | 0BSD | npm `htmx.org` |
| `fuentes/` | Mulish y JetBrains Mono (variables, subconjunto latin) | 5.3.0 | SIL OFL 1.1 | npm `@fontsource-variable/mulish` y `@fontsource-variable/jetbrains-mono` |
| `lucide/` | Iconos Lucide (solo los que se usan, en `iconos.svg`) | 1.73.0 | ISC | npm `lucide-static` |

Los paquetes de npm se descargaron del registro oficial y se comprobó su huella SHA-512 contra la
que publica npm.

**No se usa nada de los kits del hospital** (BELDesign ni el kit BEL): son software propietario
del Sanatorio Español y su licencia no permite usarlos fuera de él.

## Agregar un icono

1. Busque el nombre en https://lucide.dev (p. ej. `circle-check`).
2. Copie el contenido del `<svg>` de `lucide-static@1.73.0/icons/<nombre>.svg` dentro de un
   `<symbol id="<nombre>" ...>` nuevo en `lucide/iconos.svg`, con los mismos atributos que los demás.
3. Úselo en una vista: `@Html.Icono("<nombre>")`.
