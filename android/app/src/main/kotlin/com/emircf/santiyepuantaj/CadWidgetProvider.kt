package com.emircf.santiyepuantaj

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class CadWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        appWidgetIds.forEach { appWidgetId ->
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (
            intent.action == AppWidgetManager.ACTION_APPWIDGET_UPDATE ||
            intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, CadWidgetProvider::class.java)
            appWidgetManager.getAppWidgetIds(component).forEach { id ->
                updateWidget(context, appWidgetManager, id)
            }
        }
    }

    private fun updateWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int
    ) {
        val cadIntent = createWidgetDeepLinkIntent(context, "/cad", 20260441)
        val views = RemoteViews(context.packageName, R.layout.cad_widget).apply {
            setOnClickPendingIntent(R.id.cadWidgetRoot, cadIntent)
            setOnClickPendingIntent(R.id.cadCtaButton, cadIntent)
        }
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
