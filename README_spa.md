<!-- =============================================================================
EH3D-IOS-CONTROL
Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/EH3D_BANNER.svg" alt="EH3D-IOS-CONTROL banner" width="100%">
</p>

# 🍎 EH3D-IOS-CONTROL

<p align="center"><a href="README.md">🇺🇸 English</a> | 🇪🇸 <b>Español</b> | <a href="README_fra.md">🇫🇷 Français</a> | <a href="README_ita.md">🇮🇹 Italiano</a> | <a href="README_deu.md">🇩🇪 Deutsch</a> | <a href="README_zho.md">🇨🇳 中文</a> | <a href="README_jpn.md">🇯🇵 日本語</a> | <a href="README_por.md">🇵🇹 Português</a></p>

### La app iPhone de los programas EH3D: sigue en tiempo real las máquinas Bungard del taller a través de EH3D-SERVER, las para, muestra el trabajo en 2D y 3D y la cámara del cabezal de taladrado

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Stack-Swift%20%2B%20SwiftUI-F05138.svg" alt="Swift, SwiftUI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Version-0.3.6-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**Comprobación de honestidad - lo que funciona hoy:** las reglas de la app (leer lo que EH3D-SERVER dice de las máquinas, los trabajos y el cabezal, la posición del cabezal a partir de los pasos hechos, la geometría 2D e isométrica, los idiomas, las comprobaciones de dirección y la conservación de la sesión) están escritas y probadas en un ordenador. Las pantallas están escritas para iPhone en el tema Forge de los programas EH3D, pero **la app no se ha ejecutado en un iPhone contra un servidor real**, la parada de emergencia nunca ha parado una máquina real y la cámara nunca ha mostrado una placa real.

**La versión 0.3.6 no está compilada ni probada en un iPhone: solo se han ejecutado las comprobaciones en Python del repositorio.**

---

> **Estado de seguridad:** esta app no es un sistema de seguridad y no sustituye a la parada de emergencia de la máquina. Su parada cancela el trabajo en curso a través del servidor, que detiene la máquina y apaga los motores; necesita que la red y el servidor funcionen. Cualquier usuario que haya entrado puede parar una máquina, también el que solo puede ver (la app da una parada por confirmada solo cuando el servidor lo dice), y desde el móvil no se inicia ningún trabajo; la contraseña solo se envía a una dirección de la red local o por https, y la sesión se guarda cifrada en el teléfono.


## 📋 De un vistazo

| | |
|---|---|
| Versión | `0.3.6` |
| Madurez | Andamiaje |
| Pruebas | 723 métodos de prueba en el paquete Swift, contados en el código (no compilados ni ejecutados para esta versión) |
| Pila tecnológica | Swift, SwiftUI |
| En hardware real | Todavía no: la app no se ha ejecutado en un iPhone, contra un servidor real ni con una máquina; lo primero que hay que probar es entrar en el EH3D-SERVER del taller. |

**Ir a:** [Resumen](#-resumen) · [Arquitectura](#-arquitectura) · [Inicio rápido](#-inicio-rápido) · [Pruebas](#-pruebas) · [Estructura](#-estructura-del-repositorio) · [Relacionados](#-proyectos-relacionados)

## 🚦 Estado del proyecto

Cada línea es una parte de este repositorio y la luz dice hasta dónde llega hoy. Se escribe con lo que el repositorio puede demostrar (pruebas, compilaciones, ejecuciones), no con lo previsto.

🟢 Hecho y verificado · 🟡 Funciona, con límites conocidos · 🟠 Hecho a medias o sin verificar · 🔴 Sin hacer o sin funcionar

| Área | Estado | Qué significa aquí |
|---|---|---|
| Software | 🟠 | Las pantallas y las reglas de la app están escritas para iPhone; las reglas compilan y se prueban sin teléfono. |
| Pruebas | 🟠 | Escritas pero no ejecutadas para esta versión; son pruebas del paquete Swift: lo que dice el servidor de la flota, los trabajos y el cabezal, la posición del cabezal, la geometría 2D e isométrica, los idiomas y las comprobaciones de dirección y versión. |
| Monitorización | 🟠 | Cada máquina del taller con su estado, su trabajo, el progreso, los pasos hechos y el tiempo que queda, leído del servidor cada segundo y medio, o al momento cuando un evento en vivo del servidor dice que algo ha cambiado (cada tres segundos mientras los dos flujos de eventos están abiertos); un aviso cuando una máquina espera al operario o se detiene. Escrito, no ejecutado contra un servidor real. |
| Conexión | 🟠 | La sesión se renueva sola en el último cuarto de su vida, se pueden listar y cerrar las sesiones abiertas, las negativas del servidor se dicen en ocho idiomas desde la misma tabla que Studio, y el tiempo de espera, los reintentos y una búsqueda opcional del servidor en la red local (apagada por defecto) son ajustes. Escrito y probado contra un servidor simulado; no ejecutado contra uno real ni en un iPhone. |
| Parada de emergencia | 🟠 | Un botón rojo que pregunta dos veces y cancela el trabajo en curso a través del servidor (una máquina o todas). Cualquier usuario que haya entrado, también el que solo puede ver. Nunca ha parado una máquina real y no sustituye a su parada física. |
| Preparar trabajos | 🟠 | Elegir taladrado, fresado, ambos o un programa de G-code y el archivo del teléfono; las herramientas del archivo con su recuento (y diámetro si el archivo lo declara), apagar herramientas, empezar por una; pausar, cancelar y seguir un trabajo detenido (de cualquier tipo) desde donde se detuvo, con el archivo guardado por el servidor; leer el interruptor de las líneas `$` de GRBL de la máquina. El servidor no tiene lista de archivos, así que el archivo se envía desde el teléfono. El trabajo se envía retenido: esta app nunca lo inicia, reanuda ni confirma; eso se hace en EH3D-STUDIO o en el panel de la máquina. Escrito, nunca ejecutado contra un servidor ni una máquina reales. |
| Visor 2D y 3D | 🟠 | La placa, los agujeros (un anillo hasta taladrarlos), las trayectorias (tenues hasta cortarlas) y el cabezal, en 2D y en una vista isométrica que gira con el dedo; la posición del cabezal es una estimación a partir de los pasos hechos. Probado como geometría, nunca visto en un teléfono. |
| Cámara del cabezal | 🟠 | La cámara del cabezal de taladrado (EH3D-NODE-BUNGARD-AUX) en MJPEG a través del servidor, sus vueltas, temperatura y salida de protección, y una medida de la mesa con el láser. Escrito, nunca ejecutado con un nodo real. |
| Actualizaciones | 🟠 | Mira la última release de este proyecto en GitHub y lo dice con un enlace; una app de iPhone no puede actualizarse sola fuera de la App Store, así que la versión nueva se instala desde la release como decida la persona. |
| Máquinas de los plugins | 🟠 | La página de inicio lista las máquinas de láser, pick-and-place, placas, CNC, Gerber, CAM, impresora 3D, visión y CAD del servidor con una insignia SOLO SIMULADOR (nada se muestra como probado en hardware), sus enclavamientos en rojo, una parada de emergencia con un toque y sin preguntas, la liberación de un enclavamiento solo para administradores (con doble confirmación), la cola de cada máquina (cada trabajo muestra un código corto de su hash con una insignia -sin autorizar, autorizado o caducado-; un operario puede cancelarlo, pero el móvil nunca lo autoriza ni lo inicia: eso se hace en EH3D-STUDIO o en el panel de la máquina), los límites de temperatura de una impresora y, para un administrador, los interruptores del servidor que vienen apagados por defecto. Escrito y probado contra un servidor simulado; nunca ejecutado en un iPhone ni con una máquina real. |
| Ajustes del servidor | 🟠 | Una página en Más dibuja cada ajuste e interruptor del servidor desde su contrato (185 claves en 18 grupos; se lee del servidor y, si no se puede, de la copia guardada en la app, en solo lectura): etiqueta, ayuda y aviso en ocho idiomas, el valor en vigor, el valor por defecto con un botón para restaurarlo, si el cambio se aplica ya o necesita reinicio y el control de su tipo. Cualquier otro usuario (visor, operador) lee la vista ligera de los valores en vigor (`GET /settings/values`, con ETag para que una página sin cambios cueste unos pocos bytes) con las etiquetas de la copia, en solo lectura, y se le avisa cuando la lista de ajustes del servidor no es la copia de la app; una clave que el servidor no muestra se marca como tal. Un administrador cambia las 46 claves que el servidor cambia en marcha (y `network_open`, que espera a un reinicio) y se le pregunta una segunda vez en las de riesgo; las otras 138 se muestran con la nota de que se fijan en server.cfg; un secreto nunca se muestra. Escrito y probado contra un servidor simulado; nunca ejecutado contra uno real. 11 de los fijados en server.cfg (cuánto se guardan las listas, cada cuánto se pregunta algo, las tareas, los niveles de aviso de salud y las líneas de registro del paquete de soporte) los puede escribir el servidor desde esta página mientras su `settings_write` esté encendido: esperan a un reinicio, y la página dice cuáles esperan. Otros 34 límites (tamaños, cantidades y tiempos, como el cuerpo más grande o el máximo de tareas) solo se pueden bajar: la página acepta un valor desde el mínimo del rango hasta el menor entre el valor en vigor y el que está esperando, dice que subirlo se hace en `server.cfg` y no ofrece el valor por defecto si es más alto; el rechazo `setting_not_stricter` (`422`) tiene su frase en ocho idiomas. |
| Nodos pick-and-place | 🟠 | La pantalla de inicio lista, solo en lectura, los nodos de alimentadores y de cabezal de las máquinas pick-and-place que guarda el servidor: tipo, dirección y máquina, listo (verde) o no (rojo) según lo cuenta el servidor, la salud que informa, el último error de su consulta y los números que dijo por última vez; el token nunca se lee ni se muestra, y los nodos se registran y se cambian en EH3D-STUDIO. En un cabezal que dice que sus boquillas no están confirmadas como aparcadas, un operario puede confirmarlo después de mirarlo y de escribir otra vez la contraseña. Escrito y probado contra un servidor simulado; nunca ejecutado con un alimentador, un cabezal ni un servidor reales. |
| Impresoras 3D | 🟠 | La página de inicio lista, solo en lectura, las impresoras 3D que vigila el servidor: salud, estado, temperaturas, progreso, tiempo restante, capa y alertas; lo que una impresora no ha dicho se muestra como desconocido, nunca como cero, no se muestra nada mientras el servidor tenga la lista apagada y no se puede enviar nada a una impresora (el código de acceso nunca se lee). Escrito y probado contra respuestas simuladas; nunca ejecutado contra una impresora, un servidor o un teléfono reales. |
| Adjuntos de proyectos | 🟠 | En Más se elige un archivo `.eh3d` guardado en el teléfono y se listan sus adjuntos: los textos y las imágenes se ven dentro de la app, de lo demás solo se puede guardar una copia, y un programa, un script, una página, un archivo comprimido o uno desconocido pregunta antes. El HTML y el SVG nunca se dibujan, nada se ejecuta, un enlace solo se escribe, un contenido que no coincide con su SHA-256 se rechaza y no se usa el servidor. Límites: 60000 entradas, 1 MiB de texto mostrado, 32 MiB de imagen y 256 MiB de copia. Escrito y probado sin teléfono; nunca se ha probado en uno. |
| Uso real | 🔴 | Todavía no: la app no se ha ejecutado en un iPhone, contra un servidor real ni con una máquina; lo primero que hay que probar es entrar en el EH3D-SERVER del taller. |
| Documentación | 🟡 | README en ocho idiomas, la ayuda de la app en 8 idiomas y las notas de la API del servidor que usa. |

## 🎯 Resumen

* Cada máquina del taller con su estado, su trabajo, el progreso, los pasos hechos y el tiempo que queda, leído del servidor cada segundo y medio, o al momento cuando un evento en vivo del servidor dice que algo ha cambiado (cada tres segundos mientras los dos flujos de eventos están abiertos); un aviso cuando una máquina espera al operario o se detiene. Escrito, no ejecutado contra un servidor real.
* Un botón rojo que pregunta dos veces y cancela el trabajo en curso a través del servidor (una máquina o todas). Cualquier usuario que haya entrado, también el que solo puede ver. Nunca ha parado una máquina real y no sustituye a su parada física.
* Desde el móvil no se inicia ningún trabajo, ni desde su página, ni desde Preparar, ni desde la cola de una máquina (CNC, láser, impresora 3D y las demás): espera a que una persona lo inicie en EH3D-STUDIO o en el panel de la máquina. El servidor decide al final; la parada, la pausa y la cancelación siguen en el móvil.
* Antes de enviar un trabajo, un resumen muestra qué hace, cuánto tarda, hasta dónde llega cada eje (la simulación en seco del plan exacto que hizo el servidor) y qué parece mal, con Enviar retenido y Cancelar; un ajuste lo apaga (activado por defecto). Escrito, nunca probado con un servidor real.
* La conexión se cuenta con honestidad: conectado, datos que envejecen (con su edad), sin conexión tras dos fallos seguidos, o una dirección que responde otro servicio, con un botón para reintentar; al pulsar PARAR sin conexión avisa de que la orden puede no llegar y de que se use la parada física de la máquina, y tras una parada la app dice si la máquina la confirmó. Escrito, nunca probado con un servidor real.
* Elegir taladrado, fresado, ambos o un programa de G-code y el archivo del teléfono; las herramientas del archivo con su recuento (y diámetro si el archivo lo declara), apagar herramientas, empezar por una; pausar, cancelar y seguir un trabajo detenido (de cualquier tipo) desde donde se detuvo, con el archivo guardado por el servidor; leer el interruptor de las líneas `$` de GRBL de la máquina. El servidor no tiene lista de archivos, así que el archivo se envía desde el teléfono. El trabajo se envía retenido: esta app nunca lo inicia, reanuda ni confirma; eso se hace en EH3D-STUDIO o en el panel de la máquina. Escrito, nunca ejecutado contra un servidor ni una máquina reales. Un taladrado que no declara cómo están escritos sus números no se adivina: elija su formato en su tarjeta (se guarda en el teléfono); el rechazo dice qué elegir.
* **Pausar un trabajo de taladrado o fresado, y el radio de la fresa:** Pausar también detiene un trabajo de taladrado o fresado, que sigue hasta el final de su agujero o trayectoria y espera con el cabezal apartado; Reanudar, pulsado en EH3D-STUDIO o en el panel de la máquina, lo deja seguir y, con el husillo parado, pregunta dos veces, nunca las dos con un toque. Un trabajo de fresado dice cuándo sus trayectorias están desplazadas el radio de la fresa y avisa cuando se usan tal como se enviaron. Probado solo contra un servidor simulado; no probado en una máquina.
* La placa, los agujeros (un anillo hasta taladrarlos), las trayectorias (tenues hasta cortarlas) y el cabezal, en 2D y en una vista isométrica que gira con el dedo; la posición del cabezal es una estimación a partir de los pasos hechos. Probado como geometría, nunca visto en un teléfono.
* La cámara del cabezal de taladrado (EH3D-NODE-BUNGARD-AUX) en MJPEG a través del servidor, sus vueltas, temperatura y salida de protección, y una medida de la mesa con el láser. Escrito, nunca ejecutado con un nodo real.
* Mira la última release de este proyecto en GitHub y lo dice con un enlace; una app de iPhone no puede actualizarse sola fuera de la App Store, así que la versión nueva se instala desde la release como decida la persona.
* Una página en Más dibuja cada ajuste e interruptor del servidor desde su contrato (185 claves en 18 grupos; se lee del servidor y, si no se puede, de la copia guardada en la app, en solo lectura): etiqueta, ayuda y aviso en ocho idiomas, el valor en vigor, el valor por defecto con un botón para restaurarlo, si el cambio se aplica ya o necesita reinicio y el control de su tipo. Un administrador cambia las 46 claves que el servidor cambia en marcha (y `network_open`, que espera a un reinicio) y se le pregunta una segunda vez en las de riesgo; las otras 138 se muestran con la nota de que se fijan en server.cfg; un secreto nunca se muestra. Escrito y probado contra un servidor simulado; nunca ejecutado contra uno real. 11 de los fijados en server.cfg (cuánto se guardan las listas, cada cuánto se pregunta algo, las tareas, los niveles de aviso de salud y las líneas de registro del paquete de soporte) los puede escribir el servidor desde esta página mientras su `settings_write` esté encendido: esperan a un reinicio, y la página dice cuáles esperan. Otros 34 límites (tamaños, cantidades y tiempos, como el cuerpo más grande o el máximo de tareas) solo se pueden bajar: la página acepta un valor desde el mínimo del rango hasta el menor entre el valor en vigor y el que está esperando, dice que subirlo se hace en `server.cfg` y no ofrece el valor por defecto si es más alto; el rechazo `setting_not_stricter` (`422`) tiene su frase en ocho idiomas.
* Un archivo G-code elegido en el teléfono se puede enviar a una impresora 3D del servidor: el servidor lo comprueba y lo deja retenido en la cola hasta que una persona lo inicie en EH3D-STUDIO o en el panel de la máquina. No se ofrece en una máquina que arranca su cola sola. Escrito contra un servidor simulado.
* Un programa elegido en el móvil puede enviarse a una máquina CNC o láser mientras el servidor lo ofrezca (apagado de fábrica): queda retenido y ningún móvil puede autorizarlo ni arrancarlo.
* Un trabajo láser en marcha o retenido se puede ajustar desde el móvil, mientras el servidor tenga el ajuste activado (apagado por defecto, solo en `server.cfg`), con los mismos límites que EH3D-STUDIO: porcentajes enteros de la potencia y de la velocidad planificadas, del 10 % al 200 % y dentro de los límites que da el servidor (más potencia o un cabezal más lento se permiten dentro de ellos). Escrito, nunca ejecutado con un láser real.
* La pantalla de inicio lista, solo en lectura, los nodos de alimentadores y de cabezal de las máquinas pick-and-place que guarda el servidor: tipo, dirección y máquina, listo (verde) o no (rojo) según lo cuenta el servidor, la salud que informa, el último error de su consulta y los números que dijo por última vez; el token nunca se lee ni se muestra, y los nodos se registran y se cambian en EH3D-STUDIO. En un cabezal que dice que sus boquillas no están confirmadas como aparcadas, un operario puede confirmarlo después de mirarlo y de escribir otra vez la contraseña. Escrito y probado contra un servidor simulado; nunca ejecutado con un alimentador, un cabezal ni un servidor reales.
* Revisiones de proyectos (retirar y restaurar, para el propietario del proyecto o un administrador, preguntando antes; no se borra ningún archivo), los procesos pick-and-place y las pruebas de material del láser que guarda el servidor (solo lectura), el dosificador y los actuadores de un nodo de cabezal (parar y apagar son inmediatos; encender una salida, un pulso, el cebado o la comprobación del cabezal piden la contraseña cada vez, y el servidor se los niega al teléfono salvo que tenga activado el interruptor `pnp_head_phone_outputs`, apagado de serie) y los archivos `.3mf` de una impresora Bambu Lab leída por la red (listar y guardar una copia; no se sube, borra ni imprime nada). Probado solo con respuestas simuladas, nunca en un teléfono, un servidor, un cabezal ni una impresora.
* La actualización del firmware de los nodos de taladrado, para un administrador mientras el servidor la tenga activada: ve los nodos registrados, pregunta a uno su versión, elige la imagen y la firma de una versión publicada, el servidor las comprueba y confirma esa misma imagen escribiendo de nuevo la contraseña (y el código de dos pasos), con el bloqueo del teléfono. El nodo se reinicia. De un nodo al que se llega por HTTPS se compara y confirma antes la huella del certificado, y si muestra otro se avisa y nunca se acepta. Los nodos se registran y revocan en EH3D-STUDIO. Necesita un servidor que pida la contraseña en esta acción. Escrito y probado solo contra respuestas simuladas, nunca ejecutado con un nodo, un servidor ni un teléfono reales. (La app de iPhone no se ha compilado.)
* Los resultados de los lotes de producción, solo en lectura: de los proyectos guardados en el servidor, cada lote con sus unidades, las no superadas y sus incidencias. Necesita un servidor con la API de fabricación; el teléfono no importa ni cambia nada. (La app de iPhone no se ha compilado.)
* La página de inicio lista, solo en lectura, las impresoras 3D que vigila el servidor: salud, estado, temperaturas, progreso, tiempo restante, capa y alertas; lo que una impresora no ha dicho se muestra como desconocido, nunca como cero, no se muestra nada mientras el servidor tenga la lista apagada y no se puede enviar nada a una impresora (el código de acceso nunca se lee). Escrito y probado contra respuestas simuladas; nunca ejecutado contra una impresora, un servidor o un teléfono reales.
* Cada impresora de la página de inicio muestra también, solo lectura, lo que dice en palabras claras (una frase corta con lo urgente que es y cada alerta explicada) y cómo fueron sus últimas impresiones, en el idioma de la app. Las palabras vienen del servidor, que solo convierte en palabras lo que dijeron las impresoras; el móvil las lee en voz alta con su propia voz solo cuando la persona lo pide, no hace sonar nada por sí mismo y no envía nada a una impresora. Un servidor que todavía no las tiene no muestra nada. Escrito, nunca ejecutado con una impresora real.
* En Más se elige un archivo `.eh3d` guardado en el teléfono y se listan sus adjuntos: los textos y las imágenes se ven dentro de la app, de lo demás solo se puede guardar una copia, y un programa, un script, una página, un archivo comprimido o uno desconocido pregunta antes. El HTML y el SVG nunca se dibujan, nada se ejecuta, un enlace solo se escribe, un contenido que no coincide con su SHA-256 se rechaza y no se usa el servidor. Límites: 60000 entradas, 1 MiB de texto mostrado, 32 MiB de imagen y 256 MiB de copia. Escrito y probado sin teléfono; nunca se ha probado en uno.
* *Más* > *Avisos* lista lo que ha pasado con los trabajos, en el idioma de la app, y los marca como leídos; la pantalla principal lista la versión de firmware de cada nodo alimentador, cabezal y cabezal de taladrado frente a la que espera el servidor (no ofrece actualizar). Ambas cosas necesitan un servidor que las tenga.
* *Más* > *Tema* ofrece los cuatro temas de EH3D-STUDIO (Forge, Paper, Neon y Midnight); Forge sigue siendo el predeterminado.
* La página de ajustes tiene el apagado de los calentadores de una impresora 3D inactiva. Mover a mano una máquina CNC o láser y el disparo de prueba siguen el interruptor del servidor: mientras está apagado (el valor por defecto del servidor) la app solo lo dice.
* Se listan los trabajos programados para una hora, con el motivo si alguno se perdió, y un operario puede quitar uno (se crean en EH3D-STUDIO, y a su hora el servidor solo lo pone en la cola, retenido). El estado de una impresora Bambu Lab se lee cuando se pide, en solo lectura. Probado solo contra respuestas simuladas. Esta parte no se ha compilado ni ejecutado en un iPhone.

* **Cuando algo falla:** un botón mantenido (mover a mano o disparo de prueba) suelta cuando el dedo se levanta, cuando el sistema quita el toque y cuando la app deja la pantalla; la parada de un láser usa la parada de emergencia del servidor, con trabajo o sin él; una respuesta que no es del servidor cuenta como fallo, también en una parada; la sesión recordada se conserva mientras el servidor no se alcanza al arrancar; la cámara se lee por la misma conexión anclada que todo lo demás. Escrito sin un Mac: no se ha compilado ni probado en un iPhone.

La página de una máquina también tiene el aro de LEDs del cabezal (apagado y tres niveles) y una tarjeta Verificación de calidad: pide al servidor que mire la placa con la cámara del cabezal de taladro, juzga los agujeros y los canales fresados y muestra el veredicto grande como un cartel (CORRECTO, NO CORRECTO o no se puede juzgar) con lo que se encontró, el perfil (estándar, paso fino, prototipo) y la calibración de la escala. Las primeras pantallas (la de inicio con la marca, la espera mientras se restaura la sesión y la de entrada con sus iconos, el ojo para la contraseña y la nota sobre lo que se guarda en el teléfono) siguen el aspecto de las otras apps de la suite.

La página de una máquina también muestra el husillo de la máquina (el original o el que lleva variador de frecuencia), con sus límites y la velocidad máxima a la que debe ajustarse el nodo; un administrador lo elige y elige qué hace el servidor con un trabajo que pide más (rechazarlo, o dejarlo pasar recortado al máximo del husillo). Un trabajo muestra los excesos con que se dejó pasar, las herramientas que se desactivaron para él y los agujeros o trayectos ya hechos que deja fuera. La página de una máquina libre tiene además Preparar trabajo: se elige qué se hace (taladrado, fresado, ambos o un programa de G-code libre) y el archivo del teléfono; el servidor lo planea, y la app lista las herramientas del archivo con su recuento, deja apagar herramientas o empezar por una (las anteriores en el orden del trabajo quedan fuera) y envía el trabajo retenido: se inicia en EH3D-STUDIO o en el panel de la máquina, nunca desde el teléfono. Con ambos se crean dos trabajos y los dos quedan retenidos. Un programa de G-code se puede pausar, cancelar y continuar desde la línea donde se detuvo; el husillo y el refrigerante solo se vuelven a encender si se activa esa opción (desactivada por defecto).

Cuando un trabajo de G-code sigue tras una parada, la app avisa antes de la confirmación de que la máquina vuelve sola al punto donde se paró y arranca el husillo si el programa lo tenía encendido; el interruptor de Preparar es solo para el refrigerante. Cuando el servidor no continúa por sí solo un trabajo detenido, la página del trabajo conserva el motivo.

La tarjeta del cabezal muestra también lo que dicen sus sensores: cómo fue la última lectura del láser (válida, señal débil, demasiada dispersión, fuera de rango, fallo del sensor) con la distancia, hace cuánto se tomó y el desfase con el que se calibró el láser; si los pulsos del sensor de giro son limpios o ruidosos y cuántos se descartaron como ruido; cuántos sensores de temperatura encontró el nodo en el hilo (y un aviso cuando solo adivina cuál leer); y la versión del nodo. Un nodo que no lo dice no muestra nada de esto. Los ajustes de la imagen de la cámara, la calibración del láser y la elección del sensor de temperatura se hacen en el panel del nodo: el servidor todavía no los transmite.

## 🧩 Papel en EH3D

EH3D-IOS-CONTROL es la pantalla de bolsillo del taller EH3D: solo habla con EH3D-SERVER, que ejecuta los trabajos en las máquinas (a través de EH3D-NODE-BUNGARD) y retransmite la cámara del cabezal de taladrado (EH3D-NODE-BUNGARD-AUX). Los trabajos se preparan en EH3D-STUDIO, BUNGARD-GUI o en esta app con Preparar trabajo; esta app los sigue y los para; nunca los inicia, reanuda ni confirma.

## 🏛️ Arquitectura

<p align="center">
  <img src="images/architecture.svg" alt="Arquitectura de EH3D-IOS-CONTROL: quién lo usa, qué contiene y de qué depende" width="100%">
</p>

Cómo encajan las partes de este repositorio: quién lo usa, qué contiene y de qué depende. La imagen se dibuja desde `docs/architecture.json` y se comprueba contra el código.

## 🖼️ Capturas de pantalla

<p align="center">
  <img src="images/screenshots/app-home.png" alt="app-home" width="30%">
</p>

<p align="center"><em>Las máquinas del taller: libres, trabajando y esperando al operario, con la parada de todas.</em></p>

<p align="center">
  <img src="images/screenshots/app-machine.png" alt="app-machine" width="30%">
</p>

<p align="center"><em>Una máquina: la parada, el trabajo en curso y la vista 2D en directo con la posición del cabezal.</em></p>

<p align="center">
  <img src="images/screenshots/app-viewer3d.png" alt="app-viewer3d" width="30%">
</p>

<p align="center"><em>La vista isométrica del mismo trabajo, girada con el dedo, y sus herramientas.</em></p>

<p align="center">
  <img src="images/screenshots/app-head.png" alt="app-head" width="30%">
</p>

<p align="center"><em>El cabezal de taladrado: la cámara a través del servidor, las vueltas, la temperatura, la salida de protección y la medida de la mesa.</em></p>

<p align="center">
  <img src="images/screenshots/app-jobs.png" alt="app-jobs" width="30%">
</p>

<p align="center"><em>Los trabajos del servidor con sus estados.</em></p>

<p align="center">
  <img src="images/screenshots/app-more.png" alt="app-more" width="30%">
</p>

<p align="center"><em>Más: la sesión, la actualización desde GitHub, el idioma y la ayuda.</em></p>

<p align="center"><em>Un dibujo de las pantallas hecho con las mismas reglas y un trabajo de ejemplo, no una captura de un teléfono: la app no se ha ejecutado en uno.</em></p>

## 🚀 Inicio rápido

Necesita un Mac con Xcode 15 o posterior y un EH3D-SERVER en la red.

```bash
swift test                                   # the rules of the app (Eh3dCore)
brew install xcodegen && xcodegen generate   # then open EH3D-IOS-CONTROL.xcodeproj
python -I tools/ci_validate.py
```

Abra la app, escriba la dirección del servidor (y el puerto 18200), pulse Conectar e inicie sesión. Un servidor sin usuarios pide el código de alta que muestra en su consola y crea el primer administrador.

## 🧪 Pruebas

`swift test` ejecuta las pruebas del paquete Eh3dCore: los lectores del JSON del servidor (flota, trabajos, cabezal, medida), la posición del cabezal y la geometría de las dos vistas, la comprobación de la dirección, la conservación cifrada de la sesión, la comparación de versiones y los idiomas (las siete tablas tienen las mismas frases y cada frase de las pantallas está en ellas). Las pantallas se compilan con Xcode y no las cubren las pruebas. También leen los ejemplos de respuestas que hacen las pruebas del servidor, de modo que una respuesta que cambia sin que la app la siga falla aquí. La CI también compila el target de la app para el simulador con XcodeGen y comprueba que la app compilada muestra la versión y el número de compilación del proyecto; esa compilación solo se puede comprobar en GitHub. Las dos apps móviles recorren además los mismos ficheros de casos (el resumen, la conexión, la parada, los avisos, las direcciones y los campos que leen), así que una no puede diferir de la otra sin que falle un test. `python -I tools/check_app_parity.py` comprueba que los ejemplos de las respuestas, el catálogo de rechazos y las tablas de los 8 idiomas son los mismos en las dos apps de móvil (solo pueden diferir las frases de lo que un sistema hace y el otro no puede, cada una con su motivo), y el CI imprime cuánto del código que guarda reglas cubren estas pruebas. Un servidor simulado que se va y vuelve (el cliente habla con un sustituto que no responde, contesta 503, contesta como otro servicio o rechaza una sesión antigua, con una ejecución de semilla fija) comprueba que la aplicación dice conectado, datos antiguos, sin conexión o servidor equivocado en el momento justo, espera más entre reintentos y vuelve a estar conectada con la primera respuesta buena. No se ha ejecutado contra un servidor real en un teléfono. `python -I tools/sync_settings_contract.py --check` comprueba que la copia del contrato de ajustes del servidor (y la tabla de las frases de su página) es válida y, con EH3D-SERVER junto a este repositorio, que es el mismo fichero que el del servidor; `check_app_parity.py` comprueba además que las dos apps llevan la misma copia y la misma tabla. La misma comprobación escribe en `ContractHash.swift` el SHA-256 de la copia y lo verifica, y la app lo compara con el `contract_hash` que da el servidor para poder avisar cuando la lista de ajustes del servidor no es su copia. Respuestas simuladas y hostiles de la lista de impresoras 3D (`printer_cases.json`, compartido por las dos apps) comprueban que lo desconocido sigue siendo desconocido, que una lista apagada no muestra nada y que la app no tiene ninguna petición que pueda enviar algo a una impresora. También prueba que una orden que mueve una máquina se envía una sola vez, que nada arranca con datos antiguos, que una orden sin respuesta dice que puede haber llegado y que un plan que llega tarde se descarta. La CI lo ejecuta con `--against-server`, que falla cuando el servidor tiene un ajuste, un aviso o un código de rechazo que la app no ha copiado. Al activar las copias de seguridad del servidor se vuelve a pedir la contraseña y, con el acceso en dos pasos, un código.

## 🏗️ Compilación y publicación

La versión vive en `eh3d.project.json` y en `project.yml`, y cada versión tiene su entrada en [CHANGELOG.md](CHANGELOG.md). La app se compila y firma con Xcode en un Mac con la cuenta de Apple del mantenedor; una release en GitHub lleva el código y, cuando se ha construido, el archivo de la app.

## 📂 Estructura del repositorio

<p align="center">
  <img src="images/repository-structure.svg" alt="Estructura del repositorio EH3D-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Versión en texto del árbol</summary>

```text
EH3D-IOS-CONTROL/
├── Sources/Eh3dCore/
│   ├── Models.swift Prepare.swift Geometry.swift     lo que dice el servidor; las reglas del dibujo
│   ├── Eh3dApi.swift Connection.swift                el cliente de la API y la conexión
│   ├── ServerEndpoint.swift SessionVault.swift       las comprobaciones de dirección y la sesión cifrada
│   ├── Tr.swift ServerErrors.swift Resources/        los 8 idiomas, los textos de las negativas
│   ├── SettingsContract.swift                        los ajustes del servidor y su contrato
│   └── MjpegParser.swift Trust.swift Support.swift   el flujo de la cámara, los pines, las piezas pequeñas
├── App/
│   ├── Eh3dApp.swift AppModel.swift                  la app y su estado
│   ├── RootView.swift HomeView.swift                 acceso, máquinas, máquina, trabajos
│   ├── Viewers.swift MoreView.swift Theme.swift      las vistas 2D y 3D, más, el tema Forge
│   ├── SettingsView.swift                            la página de ajustes del servidor
│   ├── PrepareView.swift                             la página que prepara un trabajo
│   ├── QualityView.swift SpindleView.swift           el aro de LEDs, la verificación de calidad y el husillo
│   └── Platform/                                     el llavero y los pines de certificado
├── Tests/                                            las pruebas del paquete
├── Package.swift                                     el paquete de Swift
├── project.yml                                       el proyecto de Xcode
├── docs/                                             las fuentes de las imágenes
├── tools/                                            las comprobaciones de CI
├── images/                                           banner e imágenes del README
├── .github/                                          flujo de CI
├── eh3d.project.json                                 manifiesto: versión, rol, madurez
├── CHANGELOG.md                                      qué cambió en cada versión
├── SECURITY.md SUPPORT.md                            informar de una vulnerabilidad, preguntar
├── CONTRIBUTING.md                                   cómo contribuir
├── CODE_OF_CONDUCT.md                                el código de conducta
└── LICENSE                                           la licencia
```

</details>

## 🗺️ Hoja de ruta y límites conocidos

**Límites conocidos hoy**

* La app no se ha ejecutado en un iPhone, contra un servidor real ni con una máquina.
* La posición del cabezal es una estimación a partir de los pasos hechos; el servidor no informa de la posición real de la máquina.
* La parada de emergencia pasa por el servidor y la red: no es una parada física.
* La cámara nunca ha mostrado una imagen real y la medida de la mesa nunca se ha tomado con un láser real.

**Siguiente**

* Entrar en el EH3D-SERVER del taller y seguir un trabajo real.
* Mostrar la posición real del cabezal cuando el servidor la informe.
* Los avisos funcionan solo con la app a la vista: iOS no deja que una app consulte al servidor en segundo plano a un ritmo útil, así que una máquina que espera al operario se avisa solo al abrir la app. El código de los avisos con la app cerrada (por el servicio push del servidor y Firebase) está escrito y apagado: necesita el proyecto de Firebase del dueño y la clave push de su cuenta de desarrollador de Apple, y no se ha probado.
* Elegir el archivo entre los guardados en el servidor en vez de en el teléfono (el servidor aún no tiene lista de archivos).

## 🌍 Idiomas

El README existe en inglés, español, francés, italiano, alemán, chino, japonés y portugués de Portugal. La propia app habla esos mismos ocho idiomas (los de los programas EH3D del ordenador); una frase que un idioma no tiene se muestra en inglés.

| Código | Idioma | Código | Idioma | Código | Idioma | Código | Idioma |
|---|---|---|---|---|---|---|---|
| `en` | English | `es` | Español | `it` | Italiano | `de` | Deutsch |
| `fr` | Français | `pt` | Português | `zh` | 中文 | `ja` | 日本語 |

## 🔗 Proyectos relacionados

* [EH3D-SERVER](https://github.com/JuanenRac/EH3D-SERVER): el centro de la familia EH3D: ejecuta los trabajos en las máquinas y da a esta app todo lo que muestra
* [EH3D-STUDIO](https://github.com/JuanenRac/EH3D-STUDIO): las páginas donde se añaden las máquinas y se preparan los trabajos
* [EH3D-BUNGARD-GUI](https://github.com/JuanenRac/EH3D-BUNGARD-GUI): el programa del ordenador que prepara los trabajos de taladrado y fresado y los ejecuta
* [EH3D-NODE-BUNGARD-AUX](https://github.com/JuanenRac/EH3D-NODE-BUNGARD-AUX): el nodo del cabezal de taladrado: la cámara, el láser y los sensores que muestra esta app
* [EH3D-ANDROID-CONTROL](https://github.com/JuanenRac/EH3D-ANDROID-CONTROL): las apps de Android y de iPhone son gemelas: las mismas reglas y las mismas pantallas

## 📚 Documentación

* [La API del servidor](https://github.com/JuanenRac/EH3D-SERVER/blob/main/docs/API.md): lo que esta app lee y pide.
* [Diferencias entre las apps de Android y de iPhone](docs/PLATFORM_DIFFERENCES.md): lo que el sistema obliga a que sea distinto.
* [Registro de cambios](CHANGELOG.md)

## 🤝 Contribuir y comunidad

* Antes de un pull request ejecute `swift test` y `python -I tools/ci_validate.py`: ambos deben pasar. Vea [CONTRIBUTING.md](CONTRIBUTING.md) y el [código de conducta](CODE_OF_CONDUCT.md).
* Cada texto que muestra la app está en las tablas de `Sources/Eh3dCore/Resources/i18n` en los 8 idiomas; una prueba las mantiene completas.
* Informe de una vulnerabilidad en privado: [SECURITY.md](SECURITY.md). Preguntas, ideas e informes: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTOR

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENCIA

Software: GPL-3.0-or-later. Véase [LICENSE](LICENSE). Los diseños de hardware de la suite usan CERN OHL-S.
