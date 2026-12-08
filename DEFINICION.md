# Definicion del proyecto

## Vision

RPG de mundo abierto centrado en la exploracion, la progresion y la posibilidad de modificar el entorno. La direccion general conserva la idea de un mundo persistente y compartido, pero el prototipo se reconstruye desde una base visual y tecnica mucho mas sencilla.

## Direccion visual

- Vista aerea en perspectiva, ligeramente inclinada y alineada a los ejes; no isometrica.
- Geometria temporal creada dentro de Godot con primitivas. No producir ni depender de assets de arte para este prototipo.
- Terreno representado por cubos bajos de colores simples; variaciones de color procedurales ayudan a distinguir zonas.
- Arboles de prueba construidos con un cilindro para el tronco y una esfera para la copa.
- Personaje representado inicialmente con una capsula.
- Iluminacion direccional y sombras basicas; priorizar legibilidad y rendimiento sobre el acabado.

## Alcance del prototipo actual

El proyecto arranca en un menu principal con acceso a las opciones graficas; al elegir Jugar, la escena valida un bucle minimo de exploracion en una zona limitada:

- Mapa plano de 200 x 200 celdas logicas (5 veces mas ancho y largo que la version inicial), representado por bloques visuales de 1 unidad (400 x 400). Cada ejecucion usa una semilla aleatoria para generar un patron procedural nuevo; el ruido de baja frecuencia distribuye las proporciones de agua, arena y tierra por todo el mapa, sin ordenarlas en franjas. Se puede desactivar la aleatoriedad y fijar una semilla para reproducirlo. Cada bloque conserva proporciones normalizadas de esos materiales; el color y la rugosidad se interpolan entre celdas vecinas para suavizar las transiciones. El agua oscurece el terreno hasta el 70% de proporcion; por encima de ese umbral el azul aparece progresivamente hasta el 100%, sin elevaciones ni baches pequenos.
- Arboles colocados de manera reproducible y con colision, dejando despejado el punto inicial del jugador.
- Movimiento en cuatro direcciones con WASD o flechas; mantener Shift para correr.
- Camara que acompana al personaje y permite regular el zoom con la rueda del mouse.
- Ciclo de dia y noche con iluminacion, ambiente y color del cielo variables.
- Controles del ciclo en F3: ajustar la hora y la velocidad; velocidad cero pausa el ciclo.
- Vista de desarrollo con F1: FPS, estado y velocidad del ciclo dia/noche, y proporciones de materiales bajo el cursor.
- Editor de escenarios accesible desde el menu principal: jugador oculto, camara libre con WASD, regeneracion procedural y el mismo cinturon de herramientas.
- Cinturon de herramientas: 1 selecciona el martillo y 2 la pala. El martillo coloca paredes con clic izquierdo, las gira con R y permite poner fogatas con clic derecho; Shift + clic derecho quita paredes.
- La pala permite elegir agua, arena o tierra con clic derecho y aumentar en 15 puntos porcentuales ese material en la celda bajo el cursor y sus vecinas con clic izquierdo.
- Casa de prueba con entrada, colision, luz interior y techo translucido al entrar.
- Colision contra suelo, arboles, paredes y estructura.

Los controles y la distribucion del mundo son una base de prueba, no decisiones definitivas de diseno. Paredes, fogatas y ediciones de terreno solo duran durante la sesion. Combate, inventario, guardado y multijugador siguen fuera del alcance.

## Logica de mundo a conservar

- Generacion procedural a partir de una semilla, aleatoria por defecto y fijable para reproducir una partida.
- Mundo organizado en celdas, util como base futura para colocar objetos, construir y editar terreno.
- Objetos del mundo 3D con colision.
- Separacion entre la definicion visual temporal y los sistemas de juego, para poder reemplazar las primitivas por arte mas adelante sin rehacer el movimiento o la generacion.

La version actual crea una zona fija; todavia no implementa chunks dinamicos, persistencia de cambios ni guardado de partidas. Una evolucion posterior puede dividir el mapa en chunks y guardar solo las modificaciones de los jugadores sobre la generacion base.

## Propuesta tecnica

- Motor: Godot 4 y GDScript.
- Renderizador: Compatibility, para mantener abierta la posibilidad de exportar a navegador.
- Representacion temporal: `MeshInstance3D`, `MultiMeshInstance3D`, luces 3D y formas primitivas de colision.
- Multijugador y persistencia quedan por definir y fuera del alcance de esta etapa.

## Siguientes etapas posibles

1. Validar encuadre, escala, movimiento y rendimiento de la escena 3D.
2. Separar la generacion en chunks reproducibles.
3. Ampliar la interaccion y colocacion de objetos sobre la grilla.
4. Anadir guardado local para cambios del mundo y construcciones.
5. Definir el estilo artistico y recien entonces producir o incorporar assets.

## Preguntas abiertas

1. Que sistemas de progresion y supervivencia definen el bucle principal.
2. Que cambios del mundo pueden hacer los jugadores y como se guardan.
3. Si los interiores forman parte del mismo espacio o se cargan por separado.
4. Que alcance tendra el multijugador y que datos persistiran entre wipes.
5. Que estilo visual final se adoptara una vez validada la vista 3D.
