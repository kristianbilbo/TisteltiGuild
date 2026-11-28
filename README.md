# TisteltiGuild

Addon para WoW Forever (interfaz 16001). Versión actual **0.13.3**.

En 0.13.3, Compañeros filtra por rol sin modificarlo. Perfil, equipo y objetivos se despliegan dentro de la tarjeta elegida, conservando el orden de la lista. Las tarjetas usan un icono de clase si no hay retrato disponible.

PvP abre en **Histórico oficial**: HK del mundo, HK en BG, HK totales, BG jugados y ganados, con la fecha de los datos compartidos. Lee las estadísticas que muestra el cliente (por ejemplo, las 71 HK en el mundo de la captura de referencia). **Ver temporada Tistelti** conserva las bajas observadas durante la temporada, los puntos y los rangos propios, sin convertir los totales históricos en puntos nuevos. La ficha Mi JcJ separa ambos ámbitos. Una raya significa dato desconocido, nunca cero.

Cada compañero necesita 0.13.3 o posterior y compartir el perfil para enviar el nuevo mensaje de estadísticas oficiales `I`. **Pedir actualización** solicita los perfiles; se conservan las fechas al reenviar datos de miembros desconectados. Las versiones anteriores siguen intercambiando sus datos U/V/Z, pero no pueden enviar campos que nunca leyeron. No se consultan ni inventan estadísticas privadas de otros jugadores.

Integrada la rama remota revisada `ajustes-marcos-personales` (tres commits de kristianbilbo): ajustes simplificados, marcos/acabados desbloqueados con vista previa e insignias JcJ corregidas. Revisadas las ramas y PR de ivanlod3: sin aportaciones nuevas ni pendientes identificados.

Validación de 0.13.3: `python tests/run_all.py` ejecuta diez suites Python y la regresión de reino vacío con Lua 5.1. Incluye el caso 71 HK oficiales frente a 52 de seguimiento, el protocolo I, datos desconocidos/ceros y despliegues estables de compañeros.

La validación visual en el cliente y el intercambio real entre varios jugadores siguen pendientes. Ejecutar `/reload` después de actualizar para cargar los archivos nuevos.

La versión 0.13.2 corrige el registro PvP durante combate, conserva la referencia de HK al hacer `/reload` y evita que los mensajes antiguos V/Z sobrescriban una ficha U fechada. Los contadores ausentes se muestran como desconocidos; los marcadores finales y el mérito no se duplican al recargar o repetir eventos. Se mantienen los datos guardados y los rangos obtenidos: no se inventan ni reconstruyen HK históricas sin información suficiente.

Buscar botín utiliza tarjetas opacas con icono, color de calidad, procedencia y valoración separadas. Las estimaciones tienen en cuenta clase, rol, especializaciones híbridas y armadura por nivel; los candidatos del catálogo sin comparación confirmada se identifican expresamente. Compañeros muestra retratos disponibles, nombre con color de clase, nivel, rol, conexión y accesos a perfil, equipo y objetivos. Repartir materiales diferencia destinatarios recomendados, favoritos, recetas aprendidas y pendientes. Se conservan los paisajes y la estética de la Alianza.

## Comprobación de 0.13.2

Ejecuta `python tests/run_all.py` con Python y `lupa` disponibles. Ejecuta las ocho suites Python y la prueba de reino vacío en Lua 5.1, incluida comprobación de sintaxis de todos los módulos. Las regresiones cubren HK durante combate, reload, cambios de temporada, reinicios temporales de contadores, marcadores parciales/finales, mensajes U/V/Z duplicados o desordenados, roles híbridos y reutilización de tarjetas. Los marcos de interfaz se simulan; queda pendiente confirmar la presentación y un intercambio entre dos clientes dentro de WoW Forever.

Compatibilidad de estadísticas: las firmas modernas y antiguas no asignan siempre el mismo significado al segundo resultado de las API de honor. La ficha no presenta el rango máximo como bajas deshonrosas ni las deshonrosas de ayer como honor. Referencia: [documentación de API de Blizzard, PlayerScript](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua).

Sincronización previa a esta versión: revisados `origin/main`, todas las ramas remotas, las solicitudes de cambio de `ivanlod3` y los forks del repositorio el 28/11/2026. No había cambios nuevos de Iván disponibles para integrar ni pendientes identificados. Se incorporan y comprueban los cambios locales preexistentes de Profesiones y Tema, corrigiendo su sintaxis Lua 5.1 y el control de los desplegables.

La versión 0.13.1 permite abrir el panel cuando Forever devuelve un reino vacío o ausente. Reutiliza el ámbito histórico de los datos guardados si es único y conserva los apellidos de los personajes. Durante cargas espera a disponer de la identidad del personaje; no exige un nombre de reino. Corrección confirmada dentro del juego.

Panel de grupo y hermandad, profesiones, encargos, equipo y diario de aventuras.

La versión 0.10.5 retira el módulo de posiciones de hermandad: marcadores, comunicación, integración con OpenMap, control de ubicación y comando de diagnóstico. Esta función se utiliza desde otro addon. Se conservan el acceso del minimapa y los puntos del diario.

## Materiales y privacidad

Los nombres visibles conservan los apellidos de Forever y ocultan el reino interno.

**Profesiones → Repartir materiales** muestra los destinatarios de cada objeto de las bolsas, sus recetas aprendidas y los posibles usos futuros. Abre los libros de oficios de cada personaje para actualizar los datos. Las recetas por aprender dependen de conseguirlas; los datos antiguos sólo aportan recetas aprendidas. La sincronización ampliada requiere la versión 0.10 en los otros clientes.

La estrella guarda favoritos por material y los coloca primero, manteniendo entre ellos la valoración de recetas aprendidas y por aprender. El tooltip respeta el mismo orden. El borde usa un único color: el oficio del destinatario prioritario, con preferencia por recetas aprendidas si tiene varios oficios. El dorado de misión mantiene prioridad.

La leyenda muestra iconos con su neón. Pulsa un oficio para editar su color o **Restablecer colores** para recuperar los originales; **Neón: sí/no** permite apagar los bordes. Favoritos y colores se guardan localmente y no se publican a la hermandad.

El borde se aplica también al banco nativo personal (pestañas modernas o casillas clásicas), sus bolsas y al banco de hermandad. Se actualiza al cambiar pestaña, recibir datos o vaciar una casilla. La vista Banco del addon reconoce también los objetos antiguos de hermandad guardados sólo como enlace.

## Consejo y Auctionator

El tooltip de las bolsas y del banco muestra una acción principal: enviar al destinatario prioritario, reservar para una receta futura, subastar o vender al vendedor. Los favoritos tienen prioridad explícita. Los objetos ligados y de misión se conservan; no se recomiendan para subastar. Vender al vendedor sólo se propone para grises o materiales con una comparación de precios favorable, no para equipo sin evaluar.

Auctionator es opcional. Se consulta su API pública de último precio escaneado y antigüedad, sin modificar su base de datos ni publicar subastas. Los precios de más de tres días o con fecha desconocida se muestran como pendientes de actualizar y no generan el aviso de precio alto. La referencia de vendedor es el valor de venta de `C_Item.GetItemInfo`, no el coste de compra a un vendedor.

Un halo exterior dorado pulsante con moneda marca precios altos: por defecto al menos **1 oro por unidad y cinco veces su valor de venta al vendedor**. En Repartir materiales se puede apagar el aviso y cambiar ambos umbrales. El borde interior conserva el oficio prioritario; las misiones no reciben el halo de venta. El precio guardado es una referencia bruta, no una garantía de venta ni un cálculo de rentabilidad de fabricación.

## Instalación

Extrae la carpeta `TisteltiGuild` del ZIP publicado dentro de `_forever_/Interface/AddOns/`. Debe quedar `AddOns/TisteltiGuild/TisteltiGuild.toc`. Activa el addon en el juego.

Abre el panel con `/tisteltiguild` o `/guildpanel`, y el diario con `/diarioguild`.

## Código y datos

Los archivos Lua y el manifiesto TOC están en la raíz del repositorio; las texturas están en `Media/`. El manifiesto define el orden de carga.

El addon se mantiene separado de TisteltiPlates. `DiarioGuild` es una dependencia opcional de compatibilidad con datos anteriores, no necesaria para instalaciones nuevas.

La configuración se guarda en `TisteltiGuildDB` y `TisteltiJourneyDB`. Este repositorio no incluye SavedVariables, datos de jugadores ni credenciales.

## Estado

Banco con pestañas, casillas, iconos y cantidades. Las posiciones se registran al abrir el banco.

Equipo muestra fichas en dos columnas con nombres centrados y retratos de las unidades disponibles.

Comprobaciones en Lua 5.1: distribución de fichas, retratos y reutilización de filas.

Después de actualizar los archivos con el juego abierto, ejecutar `/reload`.

Pendiente de confirmar en el juego la lectura visual del banco.

`python tests/test_guild_materials.py` (Python con `lupa`) comprueba la sintaxis Lua 5.1, favoritos por material, prioridad de un solo neón, colores y cancelación/restablecimiento del selector, recetas aprendidas/futuras, sincronización antigua/nueva. La interfaz se comprueba con marcos simulados; falta validar visualmente los últimos ajustes en WoW.

`python tests/test_material_banks.py` cubre bancos moderno, clásico y de hermandad, cambio de pestaña, pools, prioridad de misión, limpieza de casillas y combate. `python tests/test_material_advice.py` cubre recomendaciones, Auctionator ausente, precios recientes/antiguos/restringidos, favoritos, objetos ligados/de misión, umbrales configurables, tooltip sin duplicados y halo de subasta.
