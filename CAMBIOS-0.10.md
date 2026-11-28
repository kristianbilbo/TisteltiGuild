# TisteltiGuild 0.13.3

- Compañeros: filtros Todos/Tanque/Sanador/Daño sin cambiar roles, tarjetas en orden estable y despliegue de perfil, equipo y objetivos en el mismo sitio.
- PvP: lectura de las estadísticas oficiales de HK mundo/BG/totales, BG jugados/ganados y duelos. Histórico oficial como vista inicial, separado de los puntos y rangos de temporada Tistelti.
- Nuevo mensaje I para compartir los totales oficiales, con validación y fecha conservada al reenviar. Compatibilidad con U/V/Z y con datos guardados anteriores; las estadísticas no compartidas se muestran pendientes.
- Tablas PvP de mayor opacidad e iconos de clase cuando falta el retrato.
- Integrada la rama revisada ajustes-marcos-personales: ajustes simplificados, desplegables de marcos/acabados con vista previa y rutas de insignias corregidas. Sin cambios nuevos de ivanlod3 ni pendientes identificados.
- Regresiones: captura de 71 HK de mundo frente a 52 observadas, separación histórica/temporada, protocolo I y despliegues sin reordenar. Diez suites Python y prueba de reino vacío en Lua 5.1.

# TisteltiGuild 0.13.2

- PvP registra HK y fichas recibidas durante combate, conserva referencias al recargar y evita sumar otra vez las HK tras una lectura temporalmente menor.
- Mensajes U repetidos, atrasados o con la misma fecha no hacen retroceder los contadores. V/Z mantienen compatibilidad sin sobrescribir BG/mundo de una ficha fechada. La cola combina las actualizaciones PvP pendientes del mismo personaje.
- Datos desconocidos distintos de cero, marcadores de BG parciales y finales sin duplicados, mérito acumulado estable y estadísticas de honor sin confundir rango o deshonrosas con puntos.
- Buscar botín: tarjetas de mayor opacidad, iconos, calidad, procedencia y valoración; revisión de roles y atributos para especializaciones híbridas y armadura por nivel.
- Compañeros: retratos disponibles, colores de clase, nivel, rol, conexión y accesos a perfil, equipo y objetivos.
- Repartir materiales: tarjetas por destinatario, favoritos y recomendaciones visibles, recetas aprendidas y pendientes diferenciadas.
- Conservados fondos, estética de la Alianza y SavedVariables. Integrados los cambios locales previos de Profesiones/Tema con correcciones de compatibilidad.
- Pruebas existentes y nuevas regresiones reunidas en `python tests/run_all.py` (Lua 5.1). Validación visual y multicliente en WoW pendiente.
- Revisados main, ramas, PR de ivanlod3 y forks: sin aportaciones nuevas de Iván ni pendientes identificados el 28/11/2026.

# TisteltiGuild 0.13.1

- Corregido el panel que no abría cuando Forever devolvía un reino vacío o ausente.
- Se conserva el ámbito histórico de los datos guardados y la identificación por nombre y apellido.
- Equipo y mensajes de hermandad también toleran la ausencia del reino.
- Apertura comprobada dentro del juego.

# TisteltiGuild 0.13.0

- Mi personaje incorpora Logros con los requisitos, el progreso y las recompensas de marcos y acabados. En Ajustes puedes equipar los marcos desbloqueados.
- Se han corregido los recortes de los retratos y el ala del dragón. Oro se desbloquea con cinco jefes registrados, Plata con cinco campos de batalla y Carmesí con 25 bajas honorables en mundo abierto.
- El perfil permite elegir Automático, Tanque, Sanador o Daño. El rol propio se comparte. Las anotaciones de rol sobre compañeros se guardan en tu vista.
- Banco e inventario alternan entre bolsas separadas y contenido agrupado. Las novedades muestran retratos o iconos del enemigo cuando están disponibles.
- BG y Mundo tienen puntuaciones independientes. La tabla de mundo permite ordenar por HK totales o de temporada. El mérito acumulado desbloquea Recluta a los 5 puntos y Señor del Vuelo a los 3.000.

# TisteltiGuild 0.12.1

- La casilla «Mostrar marcos de rango» aparece desmarcada por defecto en Ajustes → Diseñar escudo. La elección se guarda por personaje y el mérito sigue contando.

# TisteltiGuild 0.12.0

- Quince marcos de mérito de hermandad. Gran mariscal lleva el león de la Alianza y Señor del Vuelo, el dragón de bronce.
- Los rangos se conservan entre temporadas. Señor del Vuelo se consigue con 150.000 puntos acumulados en campos de batalla o mundo abierto. Las clasificaciones siguen siendo de temporada.
- En Ajustes → Diseñar escudo puedes ocultar las decoraciones del jugador y del objetivo sin interrumpir el registro de puntos.
- Se incluyen las mejoras de profesiones, carrito, actividad de hermandad, banco y ficha JcJ preparadas desde la versión anterior.

# TisteltiGuild 0.11.1

- Ficha JcJ por personaje con marcadores finales, objetivos y ratios de los campos registrados por temporada. Accesos desde el perfil y junto a las clasificaciones de hermandad.

# TisteltiGuild 0.11.0-beta

- Profesiones muestra el catálogo del oficio, el nivel u orden del libro y los artesanos que conocen cada receta.
- La calculadora abre con una fabricación. Recetas y calculadora desglosan el precio unitario, el importe por material y el total. Los precios se estiman con los datos del vendedor, Auctionator y la hermandad.
- PvP incluye dos clasificaciones por temporada. Una cuenta campos jugados y la otra las bajas honorables observadas en el mundo abierto.
- Nuevo panel de hermandad con perfiles, equipo, objetivos de botín, carrito de encargos y ajustes de contraste.

Corrección de empaquetado 0.10.5.1-beta: TOC, Lua y Media en la raíz del repositorio para el empaquetador de CurseForge. Sin cambios funcionales.

# TisteltiGuild 0.10.5-beta

- Retirado el módulo de mapa de hermandad: envío y recepción de posiciones, marcadores, integración con OpenMap, temporizadores y comando `/tisteltimapa`.
- Retirado el control de compartir ubicación de Grupo. Se conservan el botón del minimapa, las misiones locales y los puntos del diario.
- Revisados origin/main, ramas remotas y solicitudes de ivanlod3: sin cambios pendientes encontrados en este repositorio.

# TisteltiGuild 0.10.4-beta

- Corregido el error de concatenación cuando GetNormalizedRealmName devuelve nil durante cargas o traslados. Se conserva el contexto válido anterior o uno temporal en memoria sin crear perfiles con identidad incompleta. Las actualizaciones esperan al reino disponible.

- Neón en banco nativo personal moderno/clásico y banco de hermandad. Actualización al cambiar pestaña o vaciar casillas. La vista de banco del addon resuelve también IDs de enlaces antiguos de hermandad.
- Consejo principal en tooltip: enviar, reservar, subastar o vender al vendedor según recetas y precios. Se respetan los favoritos. Los objetos ligados o de misión no reciben recomendaciones de subasta.
- Integración opcional con la API pública de Auctionator para precio y antigüedad. Halo dorado pulsante con moneda para precios recientes de al menos 1 oro por unidad y cinco veces el valor de venta al vendedor; umbrales y avisos configurables en Repartir materiales. Los precios de más de tres días o sin fecha no activan el aviso. No se publica ninguna subasta ni se calcula rentabilidad de fabricación.

- Neón de un solo color para evitar mezclas difíciles de distinguir: usa el oficio del destinatario favorito o del mejor recomendado. Si ese personaje tiene varios oficios que consumen el material, se priorizan las recetas aprendidas, después las futuras y finalmente el nombre del oficio. Cambiar favorito actualiza también el borde.

- Estrella por destinatario y material: se guarda localmente, admite varios favoritos y los coloca primero. Entre favoritos se mantiene el orden por recetas aprendidas y por aprender. La preferencia también se aplica al resumen del tooltip.
- Vista de reparto sin los párrafos explicativos al final de cada objeto. Mantiene los nombres, los recuentos y los ejemplos de recetas.
- Leyenda de profesiones con iconos y muestras de neón. Al pulsar un oficio se abre el selector de color; cancelar recupera el color anterior. **Restablecer colores** recupera la paleta original. Los colores se guardan en la configuración local de la hermandad y se aplican a las bolsas y al banco del addon.

- En **Grupo → Ubicación: sí/no** se activa el envío de posición a la hermandad. Está desactivado inicialmente, se guarda por personaje y al desactivarlo se retira el marcador de los clientes conectados.
- Nombres visibles sin el reino interno, conservando los apellidos de Forever. Aventuras tolera visitas antiguas sin hora de cierre.
- En **Profesiones → Repartir materiales**, selecciona un objeto de tus bolsas para consultar sus posibles destinatarios y recetas. El tooltip de las bolsas resume hasta tres destinatarios.
- Se priorizan recetas aprendidas y después el número de usos. Las recetas registradas como no aprendidas se muestran como uso futuro, condicionado a conseguirlas; no se presupone que el personaje pueda aprenderlas inmediatamente.
- Abre el libro de cada oficio en cada personaje para actualizar sus componentes y recetas disponibles. Los datos de otros jugadores necesitan sincronización de hermandad. El nuevo formato se intercambia entre versiones 0.10; también se reciben libros antiguos, que sólo aportan recetas aprendidas y nombres de componentes.
- Bordes de profesión en las bolsas nativas y la vista de banco del addon. Los materiales compartidos entre oficios muestran el color del oficio prioritario. Los objetos de misión conservan prioridad. Se pueden desactivar con **Neón: sí/no** en la vista de reparto.
- Las recomendaciones dependen de los libros registrados; no calculan necesidades de encargos, existencias ajenas ni envían correo automáticamente. Los libros sin escanear pueden dejar materiales sin clasificar.

Después de actualizar, ejecuta `/reload`. Pendiente de validar visualmente dentro del cliente la distribución de los nuevos bordes y tooltips.
