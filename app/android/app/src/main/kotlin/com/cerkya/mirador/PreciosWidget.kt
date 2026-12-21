package com.cerkya.mirador

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

class PreciosWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        dibujar(context, manager, ids)
    }

    companion object {
        private const val PREFERENCIAS = "FlutterSharedPreferences"
        private const val CLAVE = "flutter.mirador.widget"

        fun actualizar(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PreciosWidget::class.java))
            dibujar(context, manager, ids)
        }

        private fun dibujar(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val views = RemoteViews(context.packageName, R.layout.precios_widget)
            val contenido = leer(context)
            if (contenido == null) {
                views.setTextViewText(R.id.precios_titulo, context.getString(R.string.precios_widget_titulo))
                views.setViewVisibility(R.id.precios_fecha, View.GONE)
                views.setTextViewText(R.id.precios_lineas, context.getString(R.string.precios_widget_vacio))
            } else {
                views.setTextViewText(R.id.precios_titulo, contenido.titulo)
                views.setViewVisibility(R.id.precios_fecha, View.VISIBLE)
                views.setTextViewText(R.id.precios_fecha, contenido.fecha)
                views.setTextViewText(R.id.precios_lineas, contenido.lineas)
            }
            val abrir = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.precios_raiz, abrir)
            manager.updateAppWidget(ids, views)
        }

        private data class Contenido(val titulo: String, val fecha: String, val lineas: String)

        private fun leer(context: Context): Contenido? {
            val guardado = context.getSharedPreferences(PREFERENCIAS, Context.MODE_PRIVATE)
                .getString(CLAVE, null) ?: return null
            return try {
                val json = JSONObject(guardado)
                val lineas = json.getJSONArray("lineas")
                if (lineas.length() == 0) return null
                Contenido(
                    titulo = json.getString("titulo"),
                    fecha = json.getString("fecha"),
                    lineas = (0 until lineas.length()).joinToString("\n") { lineas.getString(it) },
                )
            } catch (e: org.json.JSONException) {
                null
            }
        }
    }
}
