package com.emircf.santiyepuantaj

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class AySonuWidgetProvider : AppWidgetProvider() {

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
            val component = ComponentName(context, AySonuWidgetProvider::class.java)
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
        val monthLabel = widgetData.getString("km_month_label", "Ay Sonu") ?: "Ay Sonu"
        val reportDays = readWidgetIntSafely(widgetData, "km_report_days")
        val workerCount = readWidgetIntSafely(widgetData, "km_worker_count")
        val siteCount = readWidgetIntSafely(widgetData, "km_site_count")
        val paymentTotal = widgetData.getString("km_payment_total", "Kilitli") ?: "Kilitli"
        val expenseTotal = widgetData.getString("km_expense_total", "Kilitli") ?: "Kilitli"

        val monthIntent = createWidgetDeepLinkIntent(context, "/month-summary", 20260431)

        val views = RemoteViews(context.packageName, R.layout.ay_sonu_widget).apply {
            setTextViewText(R.id.asMonthLabel, monthLabel)
            setTextViewText(R.id.asPaymentValue, paymentTotal)
            setTextViewText(R.id.asExpenseValue, expenseTotal)
            setTextViewText(
                R.id.asSummaryMeta,
                "$reportDays gün • $workerCount personel • $siteCount şantiye"
            )
            setOnClickPendingIntent(R.id.aySonuRoot, monthIntent)
        }
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
