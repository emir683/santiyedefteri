package com.emircf.santiyepuantaj

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class HizliAraclarWidgetProvider : AppWidgetProvider() {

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
            val component = ComponentName(context, HizliAraclarWidgetProvider::class.java)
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
        val teamName = widgetData.getString("km_team_name", "Şantiye Defteri") ?: "Şantiye Defteri"
        val workerCount = readWidgetIntSafely(widgetData, "km_worker_count")
        val siteCount = readWidgetIntSafely(widgetData, "km_site_count")

        val views = RemoteViews(context.packageName, R.layout.hizli_araclar_widget).apply {
            setTextViewText(R.id.haTeamName, teamName)
            setTextViewText(R.id.haWorkerCount, workerCount.toString())
            setTextViewText(R.id.haSiteCount, siteCount.toString())
            setOnClickPendingIntent(
                R.id.haBtnDaily,
                createWidgetDeepLinkIntent(context, "/quick-report", 20260411)
            )
            setOnClickPendingIntent(
                R.id.haBtnMonth,
                createWidgetDeepLinkIntent(context, "/month-summary", 20260412)
            )
            setOnClickPendingIntent(
                R.id.haBtnWorkers,
                createWidgetDeepLinkIntent(context, "/workers", 20260413)
            )
            setOnClickPendingIntent(
                R.id.haBtnSites,
                createWidgetDeepLinkIntent(context, "/sites", 20260414)
            )
        }
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
