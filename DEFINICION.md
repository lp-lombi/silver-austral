# Definicion del proyecto

## Vision

Juego RPG 2D de mundo abierto y multijugador, con mundo persistente, exploracion, construccion y cambios hechos por los jugadores. El juego debe poder ejecutarse en navegador. La direccion visual busca un mundo organico, con iluminacion, sombras y relieve mediante normal maps, sin que el terreno parezca una cuadricula de bloques.

## Inspiraciones

Referencias para explorar ideas de diseño, sin asumir que se replicaran sus mecanicas o contenido:

- **Argentum Online:** RPG multijugador, progresion y vida social en el mundo.
- **Rust:** supervivencia, recoleccion de recursos y construccion en un mundo persistente.
- **RimWorld:** sistemas que generan situaciones emergentes y narrativas propias.
- **Valheim:** exploracion por biomas, progresion, cooperacion y construccion.

## Decisiones tomadas

- **Perspectiva:** vista desde arriba con leve inclinacion.
- **Escala estructural:** un tile logico equivale inicialmente a 16 unidades; la altura estructural estandar es de 4 tiles (64 unidades), aunque se permiten paredes y bloques menores. La altura se proyecta en pantalla para dar una vista oblicua 2D.
- **Terreno:** generacion procedural; los jugadores podran excavar o alterar el suelo. Por ahora, los cambios afectan solo al suelo: cuevas, tuneles y otros tipos de deformacion quedan fuera del alcance inicial.
- **Interiores:** debe ser posible entrar en interiores y estar bajo techo. La tecnica para representarlos y mostrar u ocultar techos sigue abierta.
- **Construccion y objetos:** los jugadores podran construir y colocar objetos.
- **Contenido:** el equipo debe poder agregar nuevos items al catalogo con facilidad.
- **Reinicio del mundo:** se contemplan wipes, pero aun no se decidio que progreso sobrevive.
- **Territorios:** se considera usar totems para definir zonas. Sus permisos y reglas se decidiran mas adelante.
- **Escala multijugador:** todavia no definida.
- **Estilo visual:** hibrido o por decidir; se priorizan iluminacion, sombras y normal maps.

## Generacion y representacion del mundo

La propuesta es conservar una estructura logica basada en celdas, pero no mostrar necesariamente sus limites como bloques. Las celdas sirven para movimiento, colisiones y edicion; la representacion visual puede suavizar bordes y transiciones.

La generacion puede combinar campos de ruido en distintas escalas:

- Ruido de baja frecuencia para las formas amplias del terreno.
- Ruido de frecuencia media para colinas, costas y variaciones regionales.
- Ruido de alta frecuencia para detalles.
- Campos adicionales, como humedad y temperatura, para seleccionar biomas.

Las transiciones visuales deberian mezclar texturas mediante mascaras suaves. Se mezclan valores continuos como altura y mascaras, no identificadores de tiles, que representan categorias.

Como base para un mundo persistente, se propone generar chunks de forma reproducible a partir de una semilla, sus coordenadas y una version del generador. El servidor guardaria los cambios hechos por jugadores sobre ese terreno base, en lugar de guardar una copia completa del mundo. La estructura debera permitir separar cambios por temporada para facilitar futuros wipes.

## Propuesta tecnica inicial (por validar)

- **Motor:** Godot 4.
- **Lenguaje del cliente:** GDScript, para mantener viable la exportacion web.
- **Renderizado web:** disenar y probar con el renderizador Compatibility y WebGL 2.0; validar temprano luces, sombras y rendimiento en navegador.
- **Multijugador:** servidor autoritativo; WebSocket seguro (WSS) como transporte inicial compatible con clientes web.
- **Persistencia:** PostgreSQL es una opcion inicial para cuentas, personajes, inventarios, territorios y cambios del mundo. La tecnologia final depende de la escala.
- **Items:** definiciones de contenido versionadas y separadas de la logica del juego, con IDs estables para que las partidas guardadas no dependan del nombre o icono.
- **Arte:** Godot para escenas y mapas; Krita o Aseprite segun el estilo final. Blender puede evaluarse mas adelante para producir recursos o mapas de normales.

Estas son recomendaciones, no decisiones definitivas de infraestructura.

## Base de exploracion

El proyecto inicial usa Godot 4 con renderizador Compatibility y contiene:

- Una escena principal que instancia mundo, jugador e interior de prueba por separado.
- Un jugador controlable con WASD o flechas, movimiento con aceleracion y friccion, caminar por defecto y correr manteniendo Shift, camara que lo sigue y zoom regulable con la rueda del mouse. El jugador, los objetos y los fuegos ordenan su profundidad por la coordenada Y.
- Un area procedural de 7 x 7 chunks de prueba, de 17.920 unidades por lado, generada a partir de la semilla predeterminada 20261127 y campos de ruido en varias escalas. El terreno se muestrea cada 8 unidades, usa ruido de detalle mas fino para definir mejor las transiciones y distribuye arboles con colision sobre tierra firme. Cada arbol se instancia desde `scenes/world/tree.tscn` y hereda `WorldObject`, que alinea el sprite con `ground_contact_uv` y usa un oclusor definido en el editor si existe; de lo contrario, lo calcula automaticamente desde el alfa, con cache compartida. Tanto el oclusor manual como el generado se limitan al radio local de 20 px alrededor del punto de contacto para luces puntuales; ese radio se ajusta en el Inspector desde `local_shadow_radius_px`. Los objetos reciben luz puntual cuando su fuente esta debajo del punto de contacto, no cuando esta arriba. El sprite usa `assets/arbol1_n.png` como normal map; la sombra solar reutiliza el alfa completo de `assets/arbol1.png`.
- Capas de dibujo para suelo, paredes traseras, paredes delanteras y techos; las paredes delanteras se elevan 4 tiles por defecto y pueden quedar por encima del jugador.
- Construccion de paredes sobre la grilla: clic izquierdo para colocar, R para girar y Shift + clic derecho para quitar. Cada segmento ocupa un tile y tiene 4 tiles de altura; por ahora, las paredes construidas solo duran durante la sesion. El clic derecho coloca fuegos con luz calida parpadeante y sombras bloqueadas por paredes y techos.
- Ciclo solar dia/noche con velocidad y hora ajustables desde F3; a 1x, un ciclo completo dura 6 minutos. La iluminacion se mantiene mas pareja durante el dia, con transiciones mas marcadas al amanecer y atardecer. La luz direccional proyecta una sombra agrupada por construccion, y la casa incluye una luz puntual calida limitada por las sombras de las paredes. Los techos reciben luz solar, pero no luces puntuales.
- Una casa de prueba con colision, entrada y techo que se vuelve translucido cuando el jugador esta dentro.

Esta base es solo para explorar movimiento, generacion visual, capas e interiores. Todavia no incluye red, guardado persistente, edicion del terreno, inventario ni streaming dinamico: al iniciar genera un area fija de chunks alrededor del origen.

## Preguntas abiertas

1. Cuantos jugadores se esperan por zona y que significa "mundo persistente" en cuanto a disponibilidad del servidor.
2. Que permisos concede un totem y quien puede construir, modificar o destruir dentro de una zona.
3. Que datos sobreviven a un wipe: personajes, inventarios, construcciones y terreno editado.
4. Si el interior de un edificio es continuo con el exterior o se carga como un espacio separado.
5. Como se representa el techo al entrar: ocultacion, transparencia, corte de seccion u otra solucion.
6. Que limites tendra la excavacion y como se evita que afecte estructuras o zonas vecinas.
7. El estilo visual final y las herramientas de arte definitivas.

## Primer prototipo recomendado

Crear una zona pequena con terreno procedural, algunos biomas, una construccion con interior y techo, y la posibilidad de excavar y guardar un cambio. Validar el aspecto y el rendimiento en navegador antes de ampliar el mundo o fijar la infraestructura para una escala mayor.
