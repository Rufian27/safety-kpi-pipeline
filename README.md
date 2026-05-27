# Safety KPI Pipeline — Caso de Portafolio

**Rol:** Diseño, desarrollo y operación completa del sistema  
**Tipo de proyecto:** Interno, MVP → producción  
**Industria:** Operaciones de alto riesgo reguladas  
**Estado:** En operación activa

---

## 1. El problema de negocio

El área de seguridad operacional gestionaba cientos de reportes internos sin visibilidad sobre su estado de avance. No existía forma de saber cuántos estaban pendientes, cuánto tiempo llevaban abiertos, ni qué áreas concentraban el mayor rezago.

Las consecuencias eran concretas: las comunicaciones con otras áreas dependían de búsquedas manuales en el sistema fuente, los reportes de avance se preparaban a mano con datos desactualizados, y las decisiones de seguimiento se tomaban sin respaldo cuantitativo. El reporte mensual de actividad — que se distribuía a toda la organización — se construía manualmente cada mes. El costo no era solo de tiempo: era de credibilidad y de capacidad de respuesta institucional.

---

## 2. El contexto

Organización mediana del sector de operaciones reguladas, con procesos de seguridad auditados por autoridad competente. Al inicio del proyecto, la madurez de datos era baja: sin infraestructura analítica, sin pipelines automatizados, y con dependencia total del sistema operativo para cualquier consulta. El proyecto fue iniciativa propia dentro del rol operacional, sin equipo de datos de respaldo.

---

## 3. La solución

Se diseñó e implementó un sistema de datos end-to-end compuesto por tres componentes:

**Pipeline de extracción y persistencia**  
Conexión directa a la API del sistema operativo con separación estricta de capas: extracción sin lógica de negocio, staging con snapshots por ejecución, y dataset de consumo analítico con contrato de datos explícito (1 fila = 1 reporte). La decisión de conservar snapshots en lugar de sobreescribir fue clave: permitió construir un historial incremental de cambios de estado sin que el sistema fuente lo proveyera. Ese historial es la base del cálculo de tiempos de resolución por área y prioridad.

**Dashboard de KPIs**  
Power BI conectado directamente a la base de datos (PostgreSQL). KPIs de backlog, antigüedad y distribución por área y prioridad, actualizados tres veces por semana. Toda la lógica de métricas vive en la capa de visualización — el pipeline no contiene lógica analítica.

**Reporte mensual automatizado**  
El componente de mayor impacto institucional. Un módulo en Python consulta la base de datos, calcula los KPIs del mes anterior (reportes recibidos, cerrados, en proceso, tasa de cierre, distribución por área, movimientos con estado anterior), construye una infografía desde cero en SVG, la renderiza como PNG y la envía por email automáticamente. El equipo la revisa y la distribuye internamente. Todo el proceso — desde la consulta hasta el envío — ocurre sin intervención manual.

**Automatización**  
GitHub Actions orquesta todo el sistema: el pipeline corre lunes, miércoles y viernes; el reporte mensual se genera el primer día de cada mes. Sin dependencia de infraestructura local.

**Criterio de diseño general:** MVP primero, sin sobreingeniería. Cada componente fue diseñado para ser reemplazable cuando el dolor operativo lo justificara — no antes.

---

## 4. Los resultados

Antes del sistema, obtener el estado del backlog tomaba entre 30 y 60 minutos de trabajo manual. Hoy toma segundos.

El reporte mensual que antes se construía a mano ahora llega automáticamente al equipo el primer día de cada mes. Se revisa, se valida, y se distribuye a toda la organización por WhatsApp. Es el output de mayor visibilidad del sistema — y el que más directamente cambió la percepción del área de seguridad frente al resto de la organización.

El historial incremental de estados permite calcular el tiempo promedio de resolución por área y prioridad — un KPI que el sistema ya tiene disponible como vista en la base de datos y que está en proceso de formalización como métrica oficial.

---

## 5. Lo que aprendí

**1. Separar extracción de transformación no es teoría — es supervivencia.**  
El script que extrae datos de la API no sabe nada de KPIs ni lógica de negocio — solo extrae y guarda. Si cambia la definición de un indicador, solo se toca la capa de transformación; la extracción no se mueve. Mezclar ambas capas significa que cada ajuste analítico requiere modificar el código que habla con la API, con riesgo de romper la ingesta. La separación permitió iterar sobre KPIs sin tocar el pipeline de extracción ni una sola vez.

**2. Los snapshots son la única forma honesta de reconstruir historia cuando el sistema fuente no la provee.**  
La mayoría de sistemas operativos exponen solo el estado actual. Si no capturas cada estado en el momento en que ocurre, no hay forma de recuperarlo después. El historial de este proyecto existe porque se decidió guardar snapshots desde el inicio — no porque se planificara calcular tiempos de resolución desde el día uno.

**3. El output que más importa no es el dashboard — es el que llega sin que nadie lo pida.**  
El dashboard existe y es útil. Pero el reporte mensual automatizado que aparece en el correo el primer día de cada mes es el que generó impacto institucional visible. La automatización de comunicación tiene más valor percibido que la automatización de infraestructura.

**4. Diseñar para el dato que todavía no necesitas.**  
El historial de eventos fue construido por una razón operacional concreta: trazabilidad. Era necesario poder auditar cuándo cambió el estado de cada reporte. Lo que no era evidente en ese momento es que existía un requerimiento normativo interno de cierre en un plazo definido — y que ese historial sería la única forma de medirlo automáticamente. El dato correcto, construido por la razón correcta, resultó ser también la respuesta al requerimiento que aún no había llegado.

---

## 6. Stack tecnológico

- **Python** — extracción (requests), transformación, historial incremental de estados, generación de infografía (SVG → PNG via cairosvg), envío de email (smtplib)
- **PostgreSQL / Supabase** — persistencia principal, historial de estados, vista de tiempos de resolución
- **Power BI** — dashboard analítico (DAX para KPIs, conexión directa a DB via Transaction Pooler)
- **GitHub Actions** — orquestación completa (pipeline 3x/semana + reporte mensual)
- **Git / GitHub** — control de versiones
- **CSV** — staging intermedio (efímero en runner, persistencia local como respaldo)

---

*Este documento describe un proyecto real desarrollado de forma independiente. Los nombres de la organización, del sistema fuente y cualquier dato sensible han sido omitidos deliberadamente.*
