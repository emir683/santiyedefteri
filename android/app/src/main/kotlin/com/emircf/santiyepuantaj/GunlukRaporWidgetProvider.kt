package com.emircf.santiyepuantaj

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class GunlukRaporWidgetProvider : AppWidgetProvider() {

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
            val component = ComponentName(context, GunlukRaporWidgetProvider::class.java)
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
        val widgetData = HomeWidgetPlugin.getData(context)
        val todayLabel = widgetData.getString("km_today_label", "Bugün") ?: "Bugün"
        val siteCount = readWidgetIntSafely(widgetData, "km_site_count")
        val workerCount = readWidgetIntSafely(widgetData, "km_worker_count")
        val quickReportIntent = createWidgetDeepLinkIntent(context, "/quick-report", 20260421)

        val views = RemoteViews(context.packageName, R.layout.gunluk_rapor_widget).apply {
            setTextViewText(R.id.grTodayLabel, todayLabel)
            setTextViewText(R.id.grTeamMeta, "$siteCount şantiye • $workerCount personel")
            setOnClickPendingIntent(R.id.gunlukRaporRoot, quickReportIntent)
            setOnClickPendingIntent(R.id.grCtaButton, quickReportIntent)
        }
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
