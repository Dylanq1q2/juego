# Última Señal · La frontera

Supervivencia 3D en primera persona para Windows x64. Empiezas por la tarde. Busca ramas, piedras y fibras, localiza agua dulce y escoge un lugar para pasar la primera noche. El objetivo de esta partida libre es prolongar la supervivencia. Al morir puedes consultar las estadísticas y empezar otro mundo.

## Primera partida

[Descargar el juego para Windows](https://github.com/Dylanq1q2/juego/releases/latest/download/Ultima-Senal-Frontera-Windows.zip)

![Bosque fronterizo durante la tarde](docs/valle.jpg)

![Cuaderno con inventario y recetas](docs/cuaderno.jpg)

1. Acércate a los recursos, míralos y pulsa **E**. En el manantial, la misma tecla te permite beber.
2. Abre el cuaderno con **Tab**, fabrica palos y después un hacha. Selecciona la herramienta para talar. El pico permite extraer mineral. Consulta los ingredientes en cada receta.
3. Fabrica una hoguera, selecciónala y mira el terreno. La previsualización indica si puedes colocarla con **clic izquierdo**. Cerca del fuego puedes asar carne desde el cuaderno. El cobertizo ayuda a protegerte del mal tiempo.
4. Usa tablones para ampliar el campamento. Coloca una mesa y acércate a ella para fabricar la mejora de hierro. Mira una pieza propia y pulsa **R** para desmontarla.

| Control | Acción |
| --- | --- |
| WASD, ratón, Espacio | Caminar, mirar, saltar |
| Mayús | Correr mientras quede energía |
| E | Recoger, trabajar o beber |
| Clic izquierdo | Golpear o colocar el módulo seleccionado |
| 1–6 | Seleccionar una casilla rápida |
| Q / X | Usar o soltar una unidad seleccionada |
| Tab / Esc | Cuaderno / pausa |
| B | Abrir la pestaña Construcción |
| Z / C | Girar el kit equipado 15° en colocación libre |
| V | Alternar colocación libre y anclaje |
| Re Pág / Av Pág | Subir o bajar la base 15 cm en modo libre |
| U | Reforzar la hoguera a la que apuntas por 4 de piedra |

El color de la vista previa indica si la pieza está lista (verde), requiere
apoyos (ámbar) o está bloqueada (rojo). Los cimientos se ajustan al suelo hasta
una altura de 3,5 m. Con anclaje activo, apunta a un borde de piso para unir
un muro, o a un muro para colocar otro encima. Para desmontar una base, retira
primero las piezas que sostiene.

El cuaderno permite fabricar entre uno y cinco lotes por acción. Una hoguera
permite preparar compota de bayas. La mesa de trabajo permite sacar cuatro
tablones de dos unidades de madera. Reforzar una hoguera amplía su alcance.

En el cuaderno puedes arrastrar una pila sobre otra casilla para intercambiarlas.
Para asignarla a la barra rápida con el teclado, selecciónala y pulsa **1–6**.
Si el destino ya está ocupado, su contenido pasa al hueco de origen. El objeto
trasladado queda equipado y aparece en la mano al volver a la partida.

## Abrir el proyecto en Godot

1. Descarga el código del repositorio y extrae el ZIP. En el gestor de proyectos de **Godot 4.7.2**, pulsa **Importar** y selecciona `project.godot`.
2. Abre `res://scenes/frontier.tscn`. La escena contiene las instancias y sus scripts. El autoload se registra en el proyecto.
3. Pulsa **F6** con esa escena abierta o **F5** desde cualquier pestaña. Para comprobar el ciclo de supervivencia, fabrica un vendaje y una hoguera, entra en la lluvia y compara tu temperatura al volver bajo techo o al fuego.
4. Para generar una copia de escritorio, instala las plantillas de exportación de esa versión en el menú **Editor** y elige **Proyecto → Exportar → Windows**. El perfil incorpora los datos del juego al ejecutable.

## Árbol y código

| Nodo de frontier.tscn | Ruta | Responsabilidad |
| --- | --- | --- |
| Frontera (Node3D) | scripts/session.gd | Acciones del jugador, fases y comunicación entre sistemas |
| World (Node3D) | scripts/world.gd | Terreno, recursos, iluminación, tiempo atmosférico y objetos soltados |
| Pack (Node) | scripts/pack.gd | Casillas, selección, peso, durabilidad y fabricación |
| Player (CharacterBody3D) | scripts/player.gd | Cámara, colisiones, movimiento, necesidades y daño |
| Camp (Node3D) | scripts/camp.gd | Previsualización, validación, colocación y retirada |
| Fauna (Node3D) | scripts/fauna.gd | Percepción, estados, combate y botín |
| Soundscape (Node) | scripts/soundscape.gd | Mezcla de ambiente y efectos sintetizados |
| Interface (CanvasLayer) | ui/interface.gd | HUD, cuaderno, inicio, pausa y derrota |

`scripts/game_manager.gd` es el autoload **GameManager**. Conserva el reloj, la fase y los contadores de la partida. `resources/supplies.gd` contiene el catálogo de pesos, pilas, herramientas y recetas. Los componentes crean sus hijos visuales, físicos y de audio al instanciarse. Las señales de daño, muerte, cambio de inventario, cambio de fase y acciones de la interfaz enlazan los sistemas con la escena principal.
