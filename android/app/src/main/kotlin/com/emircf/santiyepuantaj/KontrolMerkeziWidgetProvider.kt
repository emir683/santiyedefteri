package com.emircf.santiyepuantaj

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

internal fun createWidgetDeepLinkIntent(
    context: Context,
    path: String,
    requestCode: Int
): PendingIntent {
    val launchIntent = Intent(
        Intent.ACTION_VIEW,
        Uri.parse("santiyeapp://widget$path"),
        context,
        MainActivity::class.java
    ).apply {
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or
            Intent.FLAG_ACTIVITY_CLEAR_TOP or
            Intent.FLAG_ACTIVITY_SINGLE_TOP
    }
    return PendingIntent.getActivity(
        context,
        requestCode,
        launchIntent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
}

internal fun readWidgetIntSafely(widgetData: SharedPreferences, key: String): Int {
    return try {
        widgetData.all[key]?.toString()?.toIntOrNull() ?: 0
    } catch (_: Exception) {
        0
    }
}

class KontrolMerkeziWidgetProvider : AppWidgetProvider() {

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
            val component = ComponentName(context, KontrolMerkeziWidgetProvider::class.java)
            val widgetIds = appWidgetManager.getAppWidgetIds(component)
            widgetIds.forEach { appWidgetId ->
                updateWidget(context, appWidgetManager, appWidgetId)
            }
        }
    }

    private fun updateWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int
    ) {
        try {
            val widgetData = HomeWidgetPlugin.getData(context)
            val teamName =
                widgetData.getString("km_team_name", "Şantiye Puantaj Defteri")
                    ?: "Şantiye Puantaj Defteri"
            val monthLabel = widgetData.getString("km_month_label", "Ay Özeti") ?: "Ay Özeti"
            val todayLabel = widgetData.getString("km_today_label", "Bugün") ?: "Bugün"
            val reportDays = readWidgetIntSafely(widgetData, "km_report_days")
            val workerCount = readWidgetIntSafely(widgetData, "km_worker_count")
            val siteCount = readWidgetIntSafely(widgetData, "km_site_count")
            val paymentTotal = widgetData.getString("km_payment_total", "Kilitli") ?: "Kilitli"
            val expenseTotal = widgetData.getString("km_expense_total", "Kilitli") ?: "Kilitli"

            val dailyIntent = createWidgetDeepLinkIntent(context, "/quick-report", 20260401)
            val monthIntent = createWidgetDeepLinkIntent(context, "/month-summary", 20260402)
            val workersIntent = createWidgetDeepLinkIntent(context, "/workers", 20260403)
            val sitesIntent = createWidgetDeepLinkIntent(context, "/sites", 20260404)

            val views = RemoteViews(context.packageName, R.layout.kontrol_merkezi_widget).apply {
                setTextViewText(R.id.widgetTeamName, teamName)
                setTextViewText(R.id.widgetMonthLabel, monthLabel)
                setTextViewText(R.id.widgetTodayLabel, todayLabel)
                setTextViewText(R.id.widgetReportDaysValue, reportDays.toString())
                setTextViewText(R.id.widgetWorkerSiteValue, "$workerCount / $siteCount")
                setTextViewText(R.id.widgetPaymentValue, paymentTotal)
                setTextViewText(R.id.widgetExpenseValue, expenseTotal)
                setOnClickPendingIntent(R.id.widgetRoot, monthIntent)
                setOnClickPendingIntent(R.id.widgetQuickReportButton, dailyIntent)
                setOnClickPendingIntent(R.id.widgetMonthButton, monthIntent)
                setOnClickPendingIntent(R.id.widgetWorkersButton, workersIntent)
                setOnClickPendingIntent(R.id.widgetSitesButton, sitesIntent)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        } catch (_: Exception) {
            val fallback = RemoteViews(context.packageName, R.layout.kontrol_merkezi_widget).apply {
                setTextViewText(R.id.widgetTeamName, "Şantiye Puantaj Defteri")
                setTextViewText(R.id.widgetMonthLabel, "Kontrol Merkezi")
                setTextViewText(R.id.widgetReportDaysValue, "0")
                setTextViewText(R.id.widgetWorkerSiteValue, "0 / 0")
                setTextViewText(R.id.widgetPaymentValue, "Kilitli")
                setTextViewText(R.id.widgetExpenseValue, "Kilitli")
            }
            appWidgetManager.updateAppWidget(appWidgetId, fallback)
        }
    }
}
