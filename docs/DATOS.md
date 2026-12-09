# Datos y comparabilidad

## Fuentes disponibles en la carpeta local

Los microdatos se descargan de las instituciones productoras y se mantienen fuera del control de versiones. Este inventario refleja los archivos presentes en `data/raw/`; los `.txt` y `.xlsx` de EPH son formatos paralelos de las mismas bases.

| Carpeta | Archivos disponibles | Período y contenido |
|---|---|---|
| `argentina/` | `usu_hogar_T226.txt`, `usu_hogar_T226.xlsx`, `usu_individual_T226.txt`, `usu_individual_T226.xlsx`, `EPH_usu_2_Trim_2026_txt.zip`, `EPH_usu_2_Trim_2026_xls.zip`, `EPH_registro_2T2026.pdf` | EPH, segundo trimestre de 2026 (abril-junio); bases de hogares/personas y diseño de registro. |
| `argentina/` | `serie_cba_cbt.xls` | Serie INDEC mensual CBA/CBT por adulto equivalente, abril de 2016-octubre de 2026; incluye equivalencias por edad y sexo. |
| `argentina/` | `EPH_consideraciones_metodologicas_2t20.pdf`, `EPH_nota_metodologica_1_trim_2019.pdf` | Documentos metodológicos EPH de 2020 y 2019. |
| `brasil/` | `PNADC_012026.zip`, `PNADC_022026.zip`, `PNADC_032026.txt`, `PNADC_032026.zip` | PNAD Contínua trimestral, trimestres 1, 2 y 3 de 2026; el archivo de texto disponible corresponde al tercer trimestre. |
| `brasil/` | `dicionario_PNADC_microdados_trimestral.xls`, `input_PNADC_trimestral.txt`, `input_PNADC_trimestral.sas`, `Variaveis_PNADC_Trimestral.xls` | Diccionario de microdatos y layouts trimestrales usados para interpretar los registros; el input identifica el campo `Capital` y los offsets. |
| `brasil/` | `exporta.xls` | DIEESE, cesta alimentaria mensual de septiembre de 2026 por capital; incluye Macaé además de las capitales. |
| `brasil/` | `Dicionario_e_input_20221031.zip`, `LEIA-ME.pdf` | Documentación auxiliar fechada en 2022 y orientaciones generales. |
| `chile/` | `casen_2024.dta`, `Libro_de_codigos_Casen_2024.xlsx`, `Nota_uso_bases_de_datos_Casen_2024.pdf` | CASEN 2024; incluye ingreso corregido del hogar (`ymonecorh`), líneas oficiales del hogar (`li`, `lp`) y ponderador `expr`. |
| `chile/` | `Informe_CBA_2026_10.pdf` | Informe CBA de octubre de 2026; período distinto, no se cruza con CASEN 2024. |
| `chile/` | `base-cantidades-ix-epf-(formato-csv).csv`, `base-cantidades-ix-epf-stata.dta`, `base-gastos-ix-epf-(formato-csv).csv`, `base-gastos-ix-epf-stata.dta`, `base-personas-ix-epf-(formato-csv).csv`, `base-personas-ix-epf-stata.dta` | IX EPF 2021-2022; cantidades, gasto e información de personas/hogares. El gasto observado no es una canasta normativa. |
| `bib_raw/` | `wos_1-500.bib`, `wos_501-1000.bib`, `wos_1001-1500.bib`, `wos_1501-2000.bib`, `wos_2001-2500.bib`, `wos_2501-3000.bib`, `wos_3001-3500.bib`, `wos_3501-4000.bib` | Registros bibliográficos de la revisión. |

La raíz `data/raw/` contiene además `.gitkeep`, marcador de carpeta.

El análisis preliminar de cobertura se limita a CASEN 2024, EPH 2T 2026 y PNAD Contínua 3T 2026. Son períodos distintos: no forman una serie temporal ni una muestra regional única.

## Insumos de costo de vida y trazabilidad

El catálogo [`canastas_y_precios.csv`](../data/metadata/canastas_y_precios.csv) contiene los valores utilizados por el script de cobertura: los umbrales `li`/`lp` de CASEN 2024, CBA/CBT INDEC de abril a junio de 2026 y cesta DIEESE de septiembre de 2026 para cada capital. Cada observación registra:

- institución y URL oficial de descarga;
- nombre oficial del indicador (por ejemplo, CBA/CBT o medida local equivalente);
- valor, moneda y unidad (por persona u hogar);
- mes o período de referencia;
- cobertura geográfica y población de referencia;
- composición / metodología y enlace a su documentación;
- fecha de descarga.

La base CASEN local contiene `ymonecorh` (ingreso total corregido del hogar, sin alquiler imputado para el cálculo de pobreza), `li` (línea de indigencia), `lp` (línea de pobreza) y `pobreza`. En CASEN 2024 `li` y `lp` están expresadas como umbrales del hogar, por lo que se comparan directamente con el ingreso de hogar una vez deduplicados los registros individuales. No se sustituyen con la serie chilena de CBA de 2026. La IX EPF mide gasto observado y no reemplaza automáticamente una canasta normativa. [Metodología CASEN 2024](https://observatorio.ministeriodesarrollosocial.gob.cl/storage/docs/casen/2024/Metodologia_de_Medicion_de_la_Pobreza_por_Ingresos_2024.pdf).

Argentina dispone localmente de la serie mensual INDEC CBA/CBT por adulto equivalente y la tabla oficial de equivalencias por edad y sexo. Para esta entrega se promedian las observaciones de abril-junio de 2026 y se limita la EPH a Gran Buenos Aires (`REGION=1`); `ADECCFR` no se usa como unidades de adulto equivalente.

La PNAD trimestral identifica la capital mediante el campo `Capital`, y el diccionario permite cruzar sus códigos con las 27 capitales/distrito federal de DIEESE. `exporta.xls` además contiene Macaé, que no es una capital estatal ni tiene código `Capital` compatible y queda excluida. El trimestre de ingresos (julio-septiembre) se compara exploratoriamente con la cesta DIEESE de septiembre de 2026. La variable trimestral `VD4020` mide ingreso laboral mensual efectivo de todos los trabajos, no ingreso total del hogar ni transferencias/pensiones. Su suma por hogar se denomina **ingreso laboral efectivo agregado del hogar (`VD4020`)** y se interpreta como cota inferior de capacidad adquisitiva laboral frente a la cesta. DIEESE es una fuente independiente, no una estadística gubernamental.

Las unidades y conceptos no son idénticos: CASEN provee umbrales oficiales por hogar; INDEC expresa CBA/CBT por adulto equivalente; la cesta DIEESE es para una persona y se escala linealmente por integrantes PNAD (`V2001`) para este ejercicio. Los valores monetarios nominales en CLP, ARS y BRL no se comparan directamente. La cobertura es una comparación local exploratoria, no un índice armonizado de costo de vida.

Los valores `li`/`lp` de CASEN son promedios ponderados de umbrales por hogar derivados de los microdatos; `2024-12` se utiliza únicamente para satisfacer el campo mensual obligatorio del catálogo y no representa un mes de levantamiento independiente. Las tres observaciones INDEC mensuales se conservan por separado; el script promedia abril--junio al construir el costo de referencia trimestral. Las 27 filas DIEESE corresponden a valores observados por ciudad, sin Macaé.

Cada fila conserva fuente, fecha de verificación, moneda, unidad, geografía y definición. `reference_period` usa `AAAA-MM`; `source_type` debe ser `oficial` o `independiente`. El validador no consulta las URL: la verificabilidad y el significado del indicador deben revisarse documentalmente.

## Procedimiento exploratorio de cobertura

El script [`05_preliminary_basket_coverage.R`](../scripts/01_data_analysis/r/05_preliminary_basket_coverage.R) mantiene cada estimación en el nivel hogar y utiliza `survey`: `expr`, `varstrat` y `varunit` en CASEN; `PONDIH` en EPH (sin estrato ni UPM identificables en los TXT suministrados, por lo que los errores estándar no reproducen el diseño completo); y `V1028`, `Estrato` y `UPA` en PNAD. Reporta errores estándar e intervalos del 95 % para medias y tasas, además de media, mediana, P25 y P75 ponderados de la razón de cobertura.

| País | Ingreso y ponderador | Período/geografía | Costo de referencia |
|---|---|---|---|
| Chile | `ymonecorh`; `expr`, una observación por hogar (`folio + hogar`) | CASEN 2024, cobertura de la encuesta | `li` y `lp`, líneas oficiales de indigencia y pobreza por hogar. |
| Argentina | `ITF`; `PONDIH`, una observación por hogar (`CODUSU + NRO_HOGAR`) | EPH 2T 2026, GBA (`REGION=1`) | Promedio abril-junio 2026 de CBA/CBT por adulto equivalente, multiplicado por unidades de equivalencia calculadas con la tabla INDEC y el roster individual. |
| Brasil | Ingreso laboral efectivo agregado del hogar (`VD4020`); `V1028`, `Estrato`, `UPA` | PNADC 3T 2026, 27 capitales con cesta DIEESE | Cesta DIEESE septiembre 2026 por trabajador adulto, escalada linealmente por integrantes (`V2001`). `VD4020` no mide ingreso total domiciliario; la razón es una cota inferior de capacidad adquisitiva laboral. |

En Argentina se calcula la equivalencia por hogar a partir de edad/sexo y la tabla oficial INDEC; el análisis se restringe a GBA para coincidir con la geografía de CBA/CBT. En Brasil se emparejan los códigos `Capital` del diccionario trimestral con 27 capitales/distrito federal de DIEESE. Macaé se excluye porque no corresponde a una capital estatal ni tiene código `Capital` compatible. La cesta DIEESE de una persona se escala linealmente por `V2001`; esta aproximación no es una escala de equivalencia oficial.

La PNAD trimestral no aporta en estos archivos un ingreso total del hogar que reúna trabajo, pensiones y transferencias. El **ingreso laboral efectivo agregado del hogar (`VD4020`)** suma el ingreso mensual efectivo de todos los trabajos a nivel persona y, al excluir las fuentes no laborales no captadas, es una cota inferior de capacidad adquisitiva laboral. No se compara directamente con el ITF argentino o el ingreso total corregido de CASEN. Los períodos, territorios, monedas y umbrales son diferentes; las razones se interpretan dentro de cada país, sin ranking ni equivalencias directas.

CASEN y EPF son encuestas y períodos distintos: no se unen por hogar ni se presenta el cruce CASEN-ingreso/EPF-gasto como observación conjunta. La EPF mide gasto observado y no se usa como canasta normativa.

Los resultados agregados se guardan en `output/tables/cobertura_canastas_preliminar_2024_2026.csv`; el detalle de las capitales en `output/tables/cobertura_dieese_por_capital_3T2026.csv`; y el fragmento de tablas LaTeX en `SEMINARIO_GRADO_VICENTE_ROJAS_MURUA/capitulos/08_resultados_cobertura_comparada.tex`. Este ejercicio no estima modelos ni series históricas.

### Estadísticos para la tesis de avance

El script [`04_advance_descriptive_statistics.R`](../scripts/01_data_analysis/r/04_advance_descriptive_statistics.R) recalcula las estadísticas exploratorias de CASEN 2024 y la IX EPF 2021–2022, y genera CSV agregados en `output/tables/avance_*.csv` más el capítulo incluido por `SEMINARIO_GRADO_VICENTE_ROJAS_MURUA.tex`. El script de cobertura descrito arriba genera las tablas comparativas y su fragmento LaTeX. CASEN usa el diseño muestral (`expr`, `varstrat`, `varunit`) para promedios, medianas, proporciones, el contraste salarial y el modelo; el número de filas y las frecuencias de casos son conteos muestrales. El ingreso corregido del hogar está repetido en registros de personas, por lo que su estimación ponderada con `expr` describe registros ponderados por persona y no el promedio de hogares con un ponderador de hogar.

Para EPF, el gasto CCIF 01 se agrega por hogar y se enlaza con el conteo de personas. Los promedios usan `fe`; las medianas son no ponderadas, siguiendo el cálculo del QMD asociado. Además, el flujo reproduce el cruce intrahogar con ingreso disponible imputado por hot deck: mediana del ingreso, mediana del gasto, correlación de Spearman y hogares completos, sin ponderar. EPF registra gasto observado, no una CBA/CBT normativa, y sus resultados no se combinan con CASEN ni se usan para estimar cobertura.

La tabla descriptiva de Stata existente informa N=218.260, mientras que el archivo analítico del QMD/script contiene 218.367 filas; la clasificación oficial de pobreza tiene 218.260 casos válidos. Son universos/salidas distintas y no deben combinarse sin reconciliar esos 107 registros.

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
- La cobertura se publica como ejercicio preliminar, no como indicador plenamente armonizado: varían período, geografía, concepto de ingreso y unidad de canasta. DIEESE es una fuente independiente, no una estadística gubernamental; IPCA es un índice de precios, no un costo de canasta.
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
