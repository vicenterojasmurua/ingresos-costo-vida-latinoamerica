# Datos y comparabilidad

## Fuentes disponibles en la carpeta local

Los microdatos se descargan de las instituciones productoras y se mantienen fuera del control de versiones. Los nombres que siguen describen el inventario local conocido; confirme la licencia y los metadatos con cada fuente antes de reutilizarlos.

| País | Encuesta / archivo local | Período identificado | Uso previsto |
|---|---|---|---|
| Chile | `data/raw/chile/casen_2024.dta` | CASEN 2024 | Ingreso y composición del hogar; contiene `ymonecorh`, líneas `li`/`lp` y clasificación oficial `pobreza`. |
| Chile | `data/raw/chile/base-gastos-ix-epf-stata.dta`, `base-cantidades-ix-epf-stata.dta` y `base-personas-ix-epf-stata.dta` | IX EPF 2021–2022 | Gasto por producto, cantidades, ingresos y variables agregadas del hogar. Es consumo observado; no constituye por sí mismo la canasta normativa oficial. |
| Brasil | `data/raw/brasil/PNADC_2025_visita1_20260508.zip` y `dicionario_PNADC_microdados_2025_visita1_20260508.xls` | 2025, visita 1 | Insumo de la armonización inicial. Se selecciona `V1023 = 1`, se conserva la UF y se usa `V1032`; la categoría de área no identifica por sí sola una ciudad o capital. |
| Brasil | `data/raw/brasil/PNADC_012026.zip` | Primer trimestre de 2026 | Microdatos trimestrales disponibles localmente, pero no procesados: requieren su diccionario y ponderador específicos. No se aplica el diccionario anual 2025 a este archivo. |
| Argentina | `data/raw/argentina/usu_hogar_T126.xlsx` y `usu_individual_T126.xlsx` | EPH, primer trimestre de 2026 | Ingreso del hogar e individual, edad, sexo y ponderadores; encuesta urbana por aglomerados. No contienen gasto alimentario ni una variable ADEQ. |
| Argentina | `data/processed/argentina/usu_hogar_T126.dta` | EPH, primer trimestre de 2026 | Copia procesada local del archivo de hogares; no se versiona. |
| Regional | `data/raw/bib_raw/wos_*.bib` | Consulta bibliográfica del proyecto | Insumo de la revisión bibliográfica y del flujo PRISMA. |

CASEN 2024, EPH 1T2026, PNAD 2025/1T2026 e IX EPF 2021–2022 no son observaciones simultáneas. No forman automáticamente una serie temporal ni una muestra regional única.

## Insumos de costo de vida disponibles y pendientes

Para estimar cobertura, descargue y documente para cada fuente como mínimo:

- institución y URL oficial de descarga;
- nombre oficial del indicador (por ejemplo, CBA/CBT o medida local equivalente);
- valor, moneda y unidad (por persona u hogar);
- mes o período de referencia;
- cobertura geográfica y población de referencia;
- composición / metodología y enlace a su documentación;
- fecha de descarga.

La base CASEN local sí contiene `ymonecorh` (ingreso corregido del hogar sin alquiler imputado para calcular pobreza), `li` (línea de indigencia), `lp` (línea de pobreza) y `pobreza` (clasificación por ingresos); sus nombres y etiquetas se verificaron en el libro de códigos CASEN 2024 local. Se reporta la clasificación oficial y no se reconstruye mediante una división simple por integrantes: eso no reproduce necesariamente el método oficial ni sus ajustes. Estos campos no son una serie independiente de observaciones mensuales por territorio para incorporar sin más al catálogo de canastas. La EPF chilena mide gasto y cantidades observadas, no reemplaza automáticamente una canasta normativa. Chile publica una CBA mensual a través del Ministerio de Desarrollo Social y Familia; los informes a partir de enero de 2026 aplican una metodología actualizada respecto de la serie anterior, por lo que debe documentarse cualquier quiebre. [Serie histórica CBA de Chile](https://observatorio.ministeriodesarrollosocial.gob.cl/historico-cba-2014) y [metodología de pobreza por ingresos 2024](https://observatorio.ministeriodesarrollosocial.gob.cl/storage/docs/casen/2024/Metodologia_de_Medicion_de_la_Pobreza_por_Ingresos_2024.pdf).

Argentina publica CBA y CBT mensuales para Gran Buenos Aires, con valores por adulto equivalente. Ninguna serie mensual está guardada en las bases raw locales. La EPH ofrece `ITF` e `IPCF`; el registro local define `ADECCFR` como decil del ingreso per cápita familiar para el aglomerado, no como cantidad de adulto equivalente. Aunque el archivo individual contiene sexo y edad, no se encontró localmente la tabla oficial de coeficientes necesaria para construir unidades de equivalencia; no se imputan coeficientes ni se estima cobertura. [Serie histórica INDEC CBA/CBT](https://www.indec.gob.ar/ftp/cuadros/sociedad/serie_cba_cbt.xls) y [metodología / preguntas frecuentes](https://www.indec.gob.ar/ftp/cuadros/sociedad/preguntas_frecuentes_cba_cbt.pdf).

Los microdatos PNAD locales contienen variables de ingreso, no observaciones de consumo de alimentos; tampoco hay microdatos POF locales. IBGE publica índices IPCA, entre ellos variaciones de precios de alimentación en el hogar, pero un índice de precios no es el valor monetario de una canasta. Para conservar un indicador de cobertura basado en canasta en Brasil, esta investigación propone como fuente independiente la cesta básica de alimentos de DIEESE, desagregada por capital. Debe vincularse solo con geografías compatibles y rotularse como fuente no gubernamental. Si no se logra la correspondencia territorial y temporal, no se calculará la razón de cobertura para ese caso. [IPCA IBGE / SIDRA tabla 7060](https://sidra.ibge.gov.br/tabela/7060).

Las unidades no coinciden automáticamente: Chile expresa la CBA por persona; Argentina usa adulto equivalente; las observaciones DIEESE son mensuales por capital y se refieren a una canasta de alimentación para una persona trabajadora adulta. Mantenga la unidad publicada y no convierta unidades sin aplicar la escala documentada.

Plantilla versionable para las observaciones de canastas y precios: [`data/metadata/canastas_y_precios.csv`](../data/metadata/canastas_y_precios.csv). El archivo local solo contiene encabezados: no hay valores mensuales de CBA/CBT descargados y documentados que permitan completar series independientes o estimar coberturas. Las líneas `li`/`lp` incluidas en CASEN son parte de la clasificación de pobreza de esa encuesta; no se copian como si fueran una serie mensual externa. Las URL citadas en esta guía identifican fuentes potenciales; no son observaciones descargadas ni verificadas para este análisis.

Cada fila que se incorpore debe describir una observación mensual y conservar la fuente, fecha de descarga, moneda, unidad, geografía y definición. `reference_period` debe usar `AAAA-MM`; `source_type` debe ser `oficial` o `independiente`. No invente promedios anuales o valores mensuales a partir de períodos más amplios. El validador no consulta las URL: la verificabilidad de la fuente y el significado del indicador deben revisarse documentalmente.

## Esquema armonizado propuesto

El script [`01_harmonize_households.R`](../scripts/01_data_analysis/r/01_harmonize_households.R) genera bases locales de ingresos de hogares para los tres países. Para Brasil procesa únicamente PNAD Contínua 2025, visita 1; selecciona `V1023 = 1` y conserva la UF. El valor de `V1023` identifica un tipo de área, no el municipio ni la capital; por ello la geografía de salida es UF más categoría de área y no se puede emparejar directamente con una canasta por ciudad. Usa `V1032`, el ponderador anual de primera visita con corrección por no respuesta y calibración por proyección de población; no usa `V1031`, que no tiene esa calibración. El identificador de hogar PNAD es `UPA + V1008 + V1014`; el tamaño es `V2001` y `VD5002` contiene ingreso domiciliario efectivo per cápita en reales. Véanse el [diccionario PNAD disponible en el proyecto](https://ftp.ibge.gov.br/Trabalho_e_Rendimento/Pesquisa_Nacional_por_Amostra_de_Domicilios_continua/Anual/Microdados/Visita/Visita_1/Documentacao/dicionario_PNADC_microdados_2025_visita1_20260923.xls) y la [guía de claves](https://ftp.ibge.gov.br/Trabalho_e_Rendimento/Pesquisa_Nacional_por_Amostra_de_Domicilios_continua/Anual/Microdados/Visita/Documentacao_Geral/Chaves_PNADC.pdf).

Para Argentina, el flujo limita la EPH a `REGION = 01` (Gran Buenos Aires), forma el identificador con `CODUSU + NRO_HOGAR` y retiene el ingreso familiar `ITF`, el tamaño `IX_TOT` y `PONDIH`. El ingreso per cápita resultante divide por personas del hogar y no por adulto equivalente; por tanto, no es directamente compatible con una CBA/CBT expresada por adulto equivalente. Para Chile usa `ytotcorh`, `numper` y `expr` de CASEN 2024; el ingreso per cápita se expresa por persona. Estas transformaciones producen variables descriptivas armonizadas, no una estimación conjunta ni errores estándar comparables. El archivo de costo de canasta se mantiene separado: el script no calcula cobertura mientras no haya observaciones documentadas que coincidan en período, unidad y geografía.

### Estado de los emparejamientos y control de calidad

Las bases locales identifican el período de CASEN como año 2024, el de PNAD como año 2025 (visita 1) y el de EPH como primer trimestre de 2026. Como no se ha documentado el mes de referencia del ingreso para cada base, un valor mensual de canasta del mismo año o trimestre requiere confirmación manual; el validador no lo da por compatible automáticamente.

| País | Unidad del ingreso armonizado | Geografía conservada | Control pendiente para canasta mensual |
|---|---|---|---|
| Chile | Ingreso del hogar por persona, CLP | Cobertura nacional | Verificar definición y cobertura de la CBA y determinar mes compatible con CASEN 2024. |
| Argentina | ITF dividido por personas, ARS | Gran Buenos Aires (`REGION=01`) | La CBA/CBT se expresa por adulto equivalente; requiere una escala de equivalencia válida. El trimestre no identifica el mes del ingreso. |
| Brasil | Ingreso domiciliario efectivo por persona, BRL | UF y categoría `V1023=1`; no se identifica ciudad | La unidad DIEESE de persona trabajadora adulta no se equipara automáticamente a persona; además, falta correspondencia por ciudad y mes. |

El estado actual de las tres comparaciones es **no estimable**: el catálogo no tiene observaciones y no se verifican simultáneamente período, unidad y geografía. El control de período exige `AAAA-MM` para el costo; si la encuesta solo identifica año o trimestre, informa que se requiere confirmación. La geografía se compara con el valor registrado en la base, sin coincidencias aproximadas. El ingreso por persona se compara solo con una unidad de canasta `persona`, no con `adulto equivalente` o `persona trabajadora adulta`.

El script [`03_validate_inputs.R`](../scripts/01_data_analysis/r/03_validate_inputs.R) comprueba las bases locales y evalúa cada fila del catálogo; [`00_quality_checks.R`](../scripts/01_data_analysis/r/00_quality_checks.R) contiene las reglas. Las pruebas reproducibles se ejecutan con `Rscript tests/test_quality_checks.R`. Se verifican columnas, identificadores únicos, valores finitos, ingresos/tamaños/ponderadores positivos según corresponda y consistencia de ingreso per cápita. Son controles de integridad, no una certificación del diseño muestral ni de la adecuación metodológica del ponderador para inferencia.

### Cruces preliminares de ingresos y gastos

El script [`02_preliminary_raw_results.R`](../scripts/01_data_analysis/r/02_preliminary_raw_results.R) reproduce estos resultados a partir de los microdatos locales:

- **CASEN 2024:** la variable oficial `pobreza` permite reportar distribución de personas por clasificación, usando `expr` como factor de expansión de personas. En los registros válidos, la participación ponderada es 6,9% pobreza extrema (17.525 observaciones), 10,4% pobreza no extrema (25.303) y 82,7% fuera de la pobreza (175.432). No son porcentajes de hogares ni se calculan errores estándar en este resultado exploratorio. Aunque `li` y `lp` están disponibles, no se reconstruye la clasificación a partir de una división simple del ingreso por tamaño del hogar.
- **IX EPF 2021–2022:** el cruce intrahogar enlaza el ingreso disponible `ing_disp_hog_hd` (imputado por hot deck en la base de personas) con la suma del gasto por producto de la división CCIF `01` de la base de gastos, mediante `folio_v + folio`. Hay 15.020 hogares enlazados completos; queda un hogar con gasto sin correspondencia de ingreso. Las medianas no ponderadas son 900.720 CLP de ingreso disponible y 230.077 CLP de gasto registrado CCIF 01; la correlación de rangos de Spearman es 0,396. Son estadísticos muestrales sin ajuste por tamaño del hogar ni diseño muestral. No se calcula gasto/ingreso, pues la unidad temporal del campo de gasto no queda establecida en la observación local, ni se interpreta el gasto como costo de una canasta normativa.
- **EPH Argentina:** los archivos locales permiten analizar `ITF` e `IPCF`, pero no contienen gastos de consumo. `ADECCFR` es una categoría de decil de ingreso, no una escala de adulto equivalente. Los archivos tienen edad y sexo, pero la tabla oficial de equivalencias no está entre los insumos locales; no se estima un umbral por adulto equivalente.
- **Brasil:** PNAD es una fuente de ingresos y los archivos locales no incluyen gastos de consumo ni microdatos POF. No se puede producir un cruce comparable de ingreso y gasto para este país.

CASEN y EPF son encuestas y períodos distintos, por lo que no se unen por hogar ni se presenta un cruce CASEN-ingreso/EPF-gasto como observación conjunta.

Cuando las definiciones originales lo permitan, la base derivada debe mantener una fila por hogar e incluir:

| Campo | Definición |
|---|---|
| `country` | `Chile`, `Brasil` o `Argentina`. |
| `survey` | Nombre oficial de encuesta y versión. |
| `reference_period` | Mes / trimestre / año observado. |
| `geography` | Área territorial compatible con el valor de canasta. |
| `household_id` | Identificador anonimizado local; nunca publicar identificadores. |
| `currency` | Moneda nominal original. |
| `household_income_monthly` | Ingreso monetario del hogar según concepto documentado en cada encuesta. |
| `household_size` | Personas incluidas en la definición de hogar. |
| `household_income_pc_monthly` | Ingreso mensual dividido por integrantes, si esa definición está respaldada. |
| `survey_weight` | Ponderador apropiado para la unidad de análisis (persona u hogar). |
| `basket_cost_monthly` | Valor mensual local, conservando la unidad publicada (persona, adulto equivalente o ciudad). |
| `basket_coverage` | Ingreso en la misma unidad dividido por el costo de la canasta, solo si período, unidad y territorio son compatibles. |

No fuerce campos ausentes a cero ni combine ingresos laborales individuales con costos de canasta del hogar. Conserve las variables de origen, los nombres originales y un registro de cualquier transformación. Use los diseños muestrales oficiales para estimar porcentajes o medias poblacionales.

## Límites de interpretación

- No compare directamente pesos chilenos, reales y pesos argentinos por su valor nominal.
- La razón ingreso/canasta expresa capacidad de cobertura en las unidades de cada país; no constituye una medida armonizada de calidad de vida.
- Diferencias de año, trimestre, cobertura urbana/rural, diseño muestral, subdeclaración, definición del ingreso y metodología de canastas deben informarse.
- Con los archivos actuales no se debe publicar una tasa de cobertura de los tres países hasta verificar la correspondencia de territorio, período y unidad. DIEESE no es una estadística oficial de gobierno; IPCA no es un precio de canasta.
- Los microdatos no deben subirse al repositorio sin verificar que sus términos permitan redistribución. GitHub solo recibe código, documentación y resultados publicables.

## Organización local

```text
data/
  raw/
    chile/
    brasil/
    argentina/
    bib_raw/
  processed/
    chile/
    brasil/
    argentina/
  metadata/
```
