# PALOMERO QBANO — proyecto inicial independiente

Este proyecto es nuevo y no modifica TEAM CERRAO. Empieza sin datos.

## Contenido de esta primera base
- Panel principal con seis botones de navegación.
- Pantallas separadas para Palomas, Capturas, Estadísticas, Parejas, Cuidados y Almanaque.
- Hembras y machos separados.
- Registro de palomas con datos de pedigree.
- Registro de capturas con anillo, fecha, foto y vídeo grabado desde cámara (máximo 30 segundos).
- Ranking anual y paloma con más capturas.
- Almacenamiento local independiente mediante SharedPreferences.

## Preparación en Windows
1. Instala Flutter y Android Studio si todavía no están listos.
2. Abre CMD en la carpeta del proyecto.
3. Ejecuta:
   flutter create . --platforms=android
4. Reemplaza `android/app/src/main/AndroidManifest.xml` con el archivo incluido en esta base.
5. Ejecuta:
   flutter pub get
   flutter run

## Importante: estado del prototipo
Esta es la primera base navegable, no una APK final. Faltan completar edición/eliminación de fichas, formulario completo de cría con alta automática de pichones, pedigree visual, selección de palomas existentes en capturas, reproducción de vídeos guardados, calendario real y programación/resincronización de alarmas Android (incluidos permisos y comportamiento tras reinicio). Las alarmas no deben considerarse operativas todavía.

Los archivos de foto/vídeo se guardan como rutas locales en esta primera versión; antes de una versión de uso diario se debe implementar copia segura de los medios dentro del almacenamiento privado de la app y respaldo/exportación.
