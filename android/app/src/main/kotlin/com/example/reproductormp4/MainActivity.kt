package com.example.reproductormp4

import android.app.PictureInPictureParams
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.MediaStore
import android.util.Rational
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong

class MainActivity : FlutterActivity() {
    private val CANAL_PIP = "com.example.reproductormp4/pip"
    private val CANAL_METADATOS = "com.example.reproductormp4/metadatos"
    private val CANAL_SISTEMA = "com.example.reproductormp4/sistema"
    private var canalMetodos: MethodChannel? = null
    private var canalMetadatos: MethodChannel? = null
    private var canalSistema: MethodChannel? = null
    private val ejecutorMetadatos: ExecutorService = Executors.newFixedThreadPool(3)
    private val ejecutorFramesAviso: ExecutorService = Executors.newSingleThreadExecutor()
    private val generacionFramesAviso = AtomicLong(0L)
    private val manejadorPrincipal = Handler(Looper.getMainLooper())
    private var autoPipHabilitado = false
    private var aspectNumerator = 16
    private var aspectDenominator = 9

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        canalMetodos = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_PIP)
        canalMetodos?.setMethodCallHandler { call, result ->
            when (call.method) {
                "esSoportado" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        result.success(packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE))
                    } else {
                        result.success(false)
                    }
                }
                "activarPip" -> {
                    result.success(entrarEnPip())
                }
                "configurarAutoPip" -> {
                    val habilitado = call.argument<Boolean>("habilitado") ?: false
                    val ancho = call.argument<Int>("ancho") ?: 16
                    val alto = call.argument<Int>("alto") ?: 9
                    autoPipHabilitado = habilitado
                    actualizarRelacionAspecto(ancho, alto)
                    actualizarAutoPipParams()
                    result.success(true)
                }
                "estaEnPip" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        result.success(isInPictureInPictureMode)
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }

        canalMetadatos = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_METADATOS)
        canalMetadatos?.setMethodCallHandler { call, result ->
            when (call.method) {
                "obtenerDuracionMs" -> {
                    val ruta = call.argument<String>("ruta")
                    if (ruta.isNullOrEmpty() || ejecutorMetadatos.isShutdown) {
                        result.success(0L)
                        return@setMethodCallHandler
                    }
                    try {
                        ejecutorMetadatos.execute {
                            val duracionMs = extraerDuracionMs(ruta)
                            manejadorPrincipal.post {
                                try {
                                    result.success(duracionMs)
                                } catch (_: Exception) {}
                            }
                        }
                    } catch (_: Exception) {
                        result.success(0L)
                    }
                }
                "obtenerDuraciones" -> {
                    val rutas = call.argument<List<String>>("rutas")
                    if (rutas.isNullOrEmpty() || ejecutorMetadatos.isShutdown) {
                        result.success(emptyMap<String, Long>())
                        return@setMethodCallHandler
                    }
                    try {
                        ejecutorMetadatos.execute {
                            val mapa = HashMap<String, Long>(rutas.size)
                            for (ruta in rutas) {
                                val dur = extraerDuracionMs(ruta)
                                if (dur > 0L) {
                                    mapa[ruta] = dur
                                }
                            }
                            manejadorPrincipal.post {
                                try {
                                    result.success(mapa)
                                } catch (_: Exception) {}
                            }
                        }
                    } catch (_: Exception) {
                        result.success(emptyMap<String, Long>())
                    }
                }
                "listarVideosMediaStore" -> {
                    if (ejecutorMetadatos.isShutdown) {
                        result.success(emptyList<Map<String, Any>>())
                        return@setMethodCallHandler
                    }
                    try {
                        ejecutorMetadatos.execute {
                            val videos = consultarVideosMediaStore()
                            manejadorPrincipal.post {
                                try {
                                    result.success(videos)
                                } catch (_: Exception) {}
                            }
                        }
                    } catch (_: Exception) {
                        result.success(emptyList<Map<String, Any>>())
                    }
                }
                "extraerFramesAviso" -> {
                    val ruta = call.argument<String>("ruta")
                    val tiemposRaw = call.argument<List<*>>("tiemposMs")
                    val anchoMax = (call.argument<Int>("anchoMax") ?: 220).coerceIn(120, 320)
                    val calidad = (call.argument<Int>("calidad") ?: 65).coerceIn(40, 85)
                    val pausaMs = (call.argument<Int>("pausaEntreFramesMs") ?: 120).coerceIn(0, 500)

                    if (ruta.isNullOrEmpty() || tiemposRaw.isNullOrEmpty() || ejecutorFramesAviso.isShutdown) {
                        result.success(emptyList<ByteArray>())
                        return@setMethodCallHandler
                    }
                    val tiemposMs = tiemposRaw.mapNotNull { (it as? Number)?.toLong() }
                    val idGeneracion = generacionFramesAviso.incrementAndGet()

                    try {
                        ejecutorFramesAviso.execute {
                            Process.setThreadPriority(Process.THREAD_PRIORITY_LOWEST)
                            val frames = extraerFramesClaveEnSesionUnica(
                                ruta = ruta,
                                tiemposMs = tiemposMs,
                                anchoMax = anchoMax,
                                calidad = calidad,
                                pausaMs = pausaMs.toLong(),
                                idGeneracion = idGeneracion
                            )
                            manejadorPrincipal.post {
                                try {
                                    result.success(frames)
                                } catch (_: Exception) {}
                            }
                        }
                    } catch (_: Exception) {
                        result.success(emptyList<ByteArray>())
                    }
                }
                "cancelarExtraccionFramesAviso" -> {
                    generacionFramesAviso.incrementAndGet()
                    result.success(true)
                }
                "notificarMediaScanner" -> {
                    val rutas = call.argument<List<String>>("rutas")
                    if (!rutas.isNullOrEmpty()) {
                        try {
                            MediaScannerConnection.scanFile(
                                applicationContext,
                                rutas.toTypedArray(),
                                null,
                                null
                            )
                        } catch (_: Exception) {}
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        canalSistema = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CANAL_SISTEMA)
        canalSistema?.setMethodCallHandler { call, result ->
            when (call.method) {
                "obtenerEstadoBateria" -> {
                    result.success(obtenerEstadoBateria())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun obtenerEstadoBateria(): Map<String, Any> {
        return try {
            val intentFiltro = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
            val estadoIntent = applicationContext.registerReceiver(null, intentFiltro)
            val nivel = estadoIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
            val escala = estadoIntent?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
            val porcentaje = if (nivel >= 0 && escala > 0) {
                ((nivel * 100) / escala).coerceIn(0, 100)
            } else {
                val bm = getSystemService(BATTERY_SERVICE) as? BatteryManager
                bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)?.coerceIn(0, 100) ?: -1
            }
            val estadoCarga = estadoIntent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
            val cargando = estadoCarga == BatteryManager.BATTERY_STATUS_CHARGING ||
                estadoCarga == BatteryManager.BATTERY_STATUS_FULL
            mapOf(
                "porcentaje" to porcentaje,
                "cargando" to cargando
            )
        } catch (_: Exception) {
            mapOf("porcentaje" to -1, "cargando" to false)
        }
    }

    private fun consultarVideosMediaStore(): List<Map<String, Any>> {
        val resultado = ArrayList<Map<String, Any>>()
        val proyeccion = arrayOf(
            MediaStore.Video.Media.DATA,
            MediaStore.Video.Media.SIZE,
            MediaStore.Video.Media.DATE_MODIFIED,
            MediaStore.Video.Media.DURATION
        )
        try {
            contentResolver.query(
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                proyeccion,
                null,
                null,
                null
            )?.use { cursor ->
                val idxRuta = cursor.getColumnIndex(MediaStore.Video.Media.DATA)
                val idxTamano = cursor.getColumnIndex(MediaStore.Video.Media.SIZE)
                val idxFecha = cursor.getColumnIndex(MediaStore.Video.Media.DATE_MODIFIED)
                val idxDuracion = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
                if (idxRuta < 0) return resultado

                while (cursor.moveToNext()) {
                    val ruta = cursor.getString(idxRuta) ?: continue
                    if (ruta.isEmpty()) continue
                    val rutaLower = ruta.lowercase()
                    if (rutaLower.contains("/android/data/") ||
                        rutaLower.contains("/android/obb/") ||
                        ruta.contains("/.")
                    ) {
                        continue
                    }
                    val archivo = File(ruta)
                    if (!archivo.exists() || !archivo.isFile) continue

                    val tamano = if (idxTamano >= 0) cursor.getLong(idxTamano).coerceAtLeast(0L) else archivo.length()
                    val fechaSeg = if (idxFecha >= 0) cursor.getLong(idxFecha).coerceAtLeast(0L) else 0L
                    val fechaMs = if (fechaSeg > 0L) fechaSeg * 1000L else archivo.lastModified()
                    val duracionMs = if (idxDuracion >= 0) cursor.getLong(idxDuracion).coerceAtLeast(0L) else 0L

                    resultado.add(
                        mapOf(
                            "ruta" to ruta,
                            "tamanoBytes" to tamano,
                            "fechaModMs" to fechaMs,
                            "duracionMs" to duracionMs
                        )
                    )
                }
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return resultado
    }

    /**
     * Extrae varios fotogramas clave (OPTION_CLOSEST_SYNC) abriendo una sola sesión de
     * MediaMetadataRetriever en prioridad THREAD_PRIORITY_LOWEST, escalados directamente
     * a baja resolución para no competir con el decodificador hardware de libmpv.
     */
    private fun extraerFramesClaveEnSesionUnica(
        ruta: String,
        tiemposMs: List<Long>,
        anchoMax: Int,
        calidad: Int,
        pausaMs: Long,
        idGeneracion: Long
    ): List<ByteArray> {
        val resultado = ArrayList<ByteArray>(tiemposMs.size)
        val altoMax = ((anchoMax * 9) / 16).coerceAtLeast(90)
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(ruta)
            for (i in tiemposMs.indices) {
                if (generacionFramesAviso.get() != idGeneracion || Thread.currentThread().isInterrupted) {
                    break
                }
                val tiempoUs = tiemposMs[i].coerceAtLeast(0L) * 1000L
                var bitmap: Bitmap? = null
                try {
                    bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                        retriever.getScaledFrameAtTime(
                            tiempoUs,
                            MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                            anchoMax,
                            altoMax
                        )
                    } else {
                        val crudo = retriever.getFrameAtTime(
                            tiempoUs,
                            MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                        )
                        if (crudo != null && crudo.width > anchoMax) {
                            val escala = anchoMax.toFloat() / crudo.width.toFloat()
                            val altoEsc = (crudo.height * escala).toInt().coerceAtLeast(1)
                            val escalado = Bitmap.createScaledBitmap(crudo, anchoMax, altoEsc, true)
                            if (escalado !== crudo) crudo.recycle()
                            escalado
                        } else {
                            crudo
                        }
                    }
                    if (bitmap != null) {
                        val salida = ByteArrayOutputStream(8192)
                        bitmap.compress(Bitmap.CompressFormat.JPEG, calidad, salida)
                        val bytes = salida.toByteArray()
                        if (bytes.isNotEmpty()) {
                            resultado.add(bytes)
                        }
                    }
                } catch (_: Exception) {
                    // Continuar con el siguiente fotograma si alguno falla
                } finally {
                    try {
                        bitmap?.recycle()
                    } catch (_: Exception) {}
                }

                if (pausaMs > 0L && i + 1 < tiemposMs.size) {
                    try {
                        Thread.sleep(pausaMs)
                    } catch (_: InterruptedException) {
                        break
                    }
                }
            }
        } catch (_: Exception) {
            return resultado
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {}
        }
        return resultado
    }

    private fun extraerDuracionMs(ruta: String): Long {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(ruta)
            val durStr = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
            durStr?.toLongOrNull()?.coerceAtLeast(0L) ?: 0L
        } catch (_: Exception) {
            0L
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {}
        }
    }

    private fun actualizarRelacionAspecto(ancho: Int, alto: Int) {
        if (ancho > 0 && alto > 0) {
            val ratio = ancho.toFloat() / alto.toFloat()
            // Android PiP requires aspect ratio between 1:2.39 (0.4184f) and 2.39:1 (2.39f)
            if (ratio in 0.42f..2.38f) {
                aspectNumerator = ancho
                aspectDenominator = alto
                return
            }
        }
        aspectNumerator = 16
        aspectDenominator = 9
    }

    private fun entrarEnPip(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                if (!packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) {
                    return false
                }
                val builder = PictureInPictureParams.Builder()
                    .setAspectRatio(Rational(aspectNumerator, aspectDenominator))
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    builder.setAutoEnterEnabled(autoPipHabilitado)
                }
                return enterPictureInPictureMode(builder.build())
            } catch (e: Exception) {
                return false
            }
        }
        return false
    }

    private fun actualizarAutoPipParams() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                if (packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) {
                    val builder = PictureInPictureParams.Builder()
                        .setAspectRatio(Rational(aspectNumerator, aspectDenominator))
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        builder.setAutoEnterEnabled(autoPipHabilitado)
                    }
                    setPictureInPictureParams(builder.build())
                }
            } catch (_: Exception) {}
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Si el usuario presiona Home o se sale de la app mientras se reproduce un video,
        // entra automáticamente en modo Picture-in-Picture estilo YouTube
        if (autoPipHabilitado && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !isInPictureInPictureMode) {
            entrarEnPip()
        }
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        canalMetodos?.invokeMethod("alCambiarEstadoPip", isInPictureInPictureMode)
        if (!isInPictureInPictureMode && isFinishing) {
            canalMetodos?.invokeMethod("alCerrarPipNativo", null)
        }
    }

    override fun onStop() {
        super.onStop()
        if (isFinishing) {
            canalMetodos?.invokeMethod("alCerrarPipNativo", null)
        }
    }

    override fun onDestroy() {
        generacionFramesAviso.incrementAndGet()
        ejecutorMetadatos.shutdownNow()
        ejecutorFramesAviso.shutdownNow()
        super.onDestroy()
    }
}
