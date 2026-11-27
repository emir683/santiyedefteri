import WidgetKit
import SwiftUI

private let kAppGroupId = "group.com.emrcore.santiyepuantajdefteri"

struct SantiyeWidgetData {
    let teamName: String
    let monthLabel: String
    let todayLabel: String
    let reportDays: Int
    let workerCount: Int
    let siteCount: Int
    let paymentTotal: String
    let expenseTotal: String
    let primaryHex: String
    let secondaryHex: String

    static func load() -> SantiyeWidgetData {
        let defaults = UserDefaults(suiteName: kAppGroupId)
        return SantiyeWidgetData(
            teamName: defaults?.string(forKey: "km_team_name") ?? "Şantiye Puantaj Defteri",
            monthLabel: defaults?.string(forKey: "km_month_label") ?? "Ay Özeti",
            todayLabel: defaults?.string(forKey: "km_today_label") ?? "Bugün",
            reportDays: defaults?.integer(forKey: "km_report_days") ?? 0,
            workerCount: defaults?.integer(forKey: "km_worker_count") ?? 0,
            siteCount: defaults?.integer(forKey: "km_site_count") ?? 0,
            paymentTotal: defaults?.string(forKey: "km_payment_total") ?? "Kilitli",
            expenseTotal: defaults?.string(forKey: "km_expense_total") ?? "Kilitli",
            primaryHex: defaults?.string(forKey: "km_primary_hex") ?? "#0F7C86",
            secondaryHex: defaults?.string(forKey: "km_secondary_hex") ?? "#14B8A6"
        )
    }

    static let placeholder = SantiyeWidgetData(
        teamName: "Şantiye Puantaj Defteri",
        monthLabel: "Kasım 2026",
        todayLabel: "27 Kasım Cuma",
        reportDays: 18,
        workerCount: 24,
        siteCount: 3,
        paymentTotal: "184.500 TL",
        expenseTotal: "22.400 TL",
        primaryHex: "#0F7C86",
        secondaryHex: "#14B8A6"
    )

    var primaryColor: Color { Color(hex: primaryHex) }
    var secondaryColor: Color { Color(hex: secondaryHex) }

    var dynamicAccentGradient: LinearGradient {
        LinearGradient(
            colors: [primaryColor, secondaryColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var dynamicBgGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.03, green: 0.07, blue: 0.10),
                primaryColor.opacity(0.45),
                Color(red: 0.03, green: 0.06, blue: 0.09)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

struct SantiyeEntry: TimelineEntry {
    let date: Date
    let data: SantiyeWidgetData
}

struct SantiyeProvider: TimelineProvider {
    func placeholder(in context: Context) -> SantiyeEntry {
        SantiyeEntry(date: Date(), data: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SantiyeEntry) -> Void) {
        completion(SantiyeEntry(date: Date(), data: SantiyeWidgetData.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SantiyeEntry>) -> Void) {
        let entry = SantiyeEntry(date: Date(), data: SantiyeWidgetData.load())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

// MARK: - Liquid Glass Shared Palette & Components

private enum SantiyeGlassStyle {
    static let bgGradient = LinearGradient(
        colors: [
            Color(red: 0.03, green: 0.11, blue: 0.14),
            Color(red: 0.05, green: 0.20, blue: 0.24),
            Color(red: 0.04, green: 0.12, blue: 0.16)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let accentGradient = LinearGradient(
        colors: [
            Color(red: 0.06, green: 0.49, blue: 0.53),
            Color(red: 0.08, green: 0.72, blue: 0.65)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let mintText = Color(red: 0.56, green: 0.90, blue: 0.86)
    static let chipFill = Color.white.opacity(0.08)
    static let chipStroke = Color.white.opacity(0.16)
}

private struct GlassBadge: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 9.5, weight: .heavy))
            .tracking(0.5)
            .foregroundColor(Color(red: 0.73, green: 1.0, blue: 0.97))
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(Color.white.opacity(0.11))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.8))
    }
}

private struct GlassMetricTile: View {
    let title: String
    let value: String
    var largeValue: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(SantiyeGlassStyle.mintText)
                .lineLimit(1)
            Text(value)
                .font(.system(size: largeValue ? 18 : 14, weight: .heavy))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(SantiyeGlassStyle.chipFill)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(SantiyeGlassStyle.chipStroke, lineWidth: 0.8)
        )
    }
}

private extension View {
    @ViewBuilder
    func santiyeWidgetContainerBackground(_ gradient: LinearGradient = SantiyeGlassStyle.bgGradient) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) {
                gradient
            }
        } else {
            self.background(gradient)
        }
    }
}

// MARK: - 1. Hızlı Araçlar Widget (Medium)

struct HizliAraclarWidget: Widget {
    let kind: String = "HizliAraclarWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SantiyeProvider()) { entry in
            HizliAraclarView(entry: entry)
        }
        .configurationDisplayName("Hızlı Araçlar")
        .description("Günlük rapor, ay sonu, işçiler ve şantiyelere tek dokunuşla ulaşın.")
        .supportedFamilies([.systemMedium])
    }
}

private struct HizliAraclarView: View {
    let entry: SantiyeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                GlassBadge(title: "HIZLI ARAÇLAR")
                Spacer()
                Text(entry.data.teamName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(SantiyeGlassStyle.mintText)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                quickLinkTile(
                    url: "santiyeapp://widget/quick-report",
                    icon: "plus.circle.fill",
                    title: "Rapor Gir",
                    highlighted: true
                )
                quickLinkTile(
                    url: "santiyeapp://widget/month-summary",
                    icon: "turkishlirasign.circle.fill",
                    title: "Ay Sonu",
                    highlighted: false
                )
                quickLinkTile(
                    url: "santiyeapp://widget/workers",
                    icon: "person.3.fill",
                    title: "İşçiler (\(entry.data.workerCount))",
                    highlighted: false
                )
                quickLinkTile(
                    url: "santiyeapp://widget/sites",
                    icon: "building.2.fill",
                    title: "Şantiye (\(entry.data.siteCount))",
                    highlighted: false
                )
            }
        }
        .padding(14)
        .santiyeWidgetContainerBackground(entry.data.dynamicBgGradient)
    }

    private func quickLinkTile(url: String, icon: String, title: String, highlighted: Bool) -> some View {
        Link(destination: URL(string: url)!) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(highlighted ? .white : SantiyeGlassStyle.mintText)
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .background(
                highlighted
                    ? AnyShapeStyle(SantiyeGlassStyle.accentGradient)
                    : AnyShapeStyle(SantiyeGlassStyle.chipFill)
            )
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(
                        highlighted ? Color.white.opacity(0.28) : SantiyeGlassStyle.chipStroke,
                        lineWidth: 0.8
                    )
            )
        }
    }
}

// MARK: - 2. Hızlı Günlük Rapor Widget (Small & Medium)

struct GunlukRaporWidget: Widget {
    let kind: String = "GunlukRaporWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SantiyeProvider()) { entry in
            GunlukRaporView(entry: entry)
        }
        .configurationDisplayName("Hızlı Günlük Rapor")
        .description("Ana ekrandan tek dokunuşla günlük puantaj ve rapor girin.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct GunlukRaporView: View {
    let entry: SantiyeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GlassBadge(title: "GÜNLÜK RAPOR")

            Spacer(minLength: 2)

            Text(entry.data.todayLabel)
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            Text("\(entry.data.siteCount) şantiye • \(entry.data.workerCount) personel")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(SantiyeGlassStyle.mintText)
                .lineLimit(1)

            Spacer(minLength: 4)

            HStack(spacing: 5) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("Hemen Rapor Gir")
                    .font(.system(size: 11.5, weight: .heavy))
                    .lineLimit(1)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(SantiyeGlassStyle.accentGradient)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(14)
        .widgetURL(URL(string: "santiyeapp://widget/quick-report"))
        .santiyeWidgetContainerBackground(entry.data.dynamicBgGradient)
    }
}

// MARK: - 3. Ay Sonu Raporu Widget (Medium)

struct AySonuWidget: Widget {
    let kind: String = "AySonuWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SantiyeProvider()) { entry in
            AySonuView(entry: entry)
        }
        .configurationDisplayName("Ay Sonu Raporu")
        .description("Aylık ödeme, masraf, rapor günü ve personel özetini takip edin.")
        .supportedFamilies([.systemMedium])
    }
}

private struct AySonuView: View {
    let entry: SantiyeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                GlassBadge(title: "AY SONU RAPORU")
                Spacer()
                Text(entry.data.monthLabel)
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                GlassMetricTile(
                    title: "Toplam Ödeme",
                    value: entry.data.paymentTotal,
                    largeValue: false
                )
                GlassMetricTile(
                    title: "Toplam Masraf",
                    value: entry.data.expenseTotal,
                    largeValue: false
                )
            }

            HStack {
                Text("\(entry.data.reportDays) gün • \(entry.data.workerCount) personel • \(entry.data.siteCount) şantiye")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.88))
                    .lineLimit(1)
                Spacer()
                Text("Detay ›")
                    .font(.system(size: 10.5, weight: .heavy))
                    .foregroundColor(SantiyeGlassStyle.mintText)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(14)
        .widgetURL(URL(string: "santiyeapp://widget/month-summary"))
        .santiyeWidgetContainerBackground(entry.data.dynamicBgGradient)
    }
}

// MARK: - 4. Kontrol Merkezi — Hepsi Bir Arada Widget (Large)

struct KontrolMerkeziWidget: Widget {
    let kind: String = "KontrolMerkeziWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SantiyeProvider()) { entry in
            KontrolMerkeziView(entry: entry)
        }
        .configurationDisplayName("Kontrol Merkezi (Tümü)")
        .description("Ay sonu özeti, günlük rapor ve hızlı araçlar tek ekranda.")
        .supportedFamilies([.systemLarge])
    }
}

private struct KontrolMerkeziView: View {
    let entry: SantiyeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                GlassBadge(title: "KONTROL MERKEZİ")
                Spacer()
                Text(entry.data.todayLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(SantiyeGlassStyle.mintText)
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.data.teamName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(SantiyeGlassStyle.mintText)
                    .lineLimit(1)
                Text(entry.data.monthLabel)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                GlassMetricTile(title: "Rapor Günü", value: "\(entry.data.reportDays)")
                GlassMetricTile(title: "Personel / Şantiye", value: "\(entry.data.workerCount) / \(entry.data.siteCount)")
            }

            HStack(spacing: 8) {
                GlassMetricTile(title: "Ay Ödemesi", value: entry.data.paymentTotal, largeValue: false)
                GlassMetricTile(title: "Ay Masrafı", value: entry.data.expenseTotal, largeValue: false)
            }

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Link(destination: URL(string: "santiyeapp://widget/quick-report")!) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("Rapor Gir")
                            .font(.system(size: 11, weight: .heavy))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(SantiyeGlassStyle.accentGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }

                compactLink(url: "santiyeapp://widget/month-summary", label: "Ay Sonu")
                compactLink(url: "santiyeapp://widget/workers", label: "İşçiler")
                compactLink(url: "santiyeapp://widget/sites", label: "Şantiye")
            }
        }
        .padding(16)
        .santiyeWidgetContainerBackground(entry.data.dynamicBgGradient)
    }

    private func compactLink(url: String, label: String) -> some View {
        Link(destination: URL(string: url)!) {
            Text(label)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background(SantiyeGlassStyle.chipFill)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(SantiyeGlassStyle.chipStroke, lineWidth: 0.8)
                )
        }
    }
}
