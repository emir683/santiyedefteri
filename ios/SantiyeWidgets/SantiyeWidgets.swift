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
        todayLabel: "28 Kasım Cumartesi",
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

    var accentGradient: LinearGradient {
        LinearGradient(
            colors: [secondaryColor, primaryColor],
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

// MARK: - Obsidian Liquid Glass Design System (Matches GlassPageSurface + GlassSectionCard)

private struct ObsidianLiquidCanvas: View {
    let primary: Color
    let secondary: Color

    var body: some View {
        ZStack {
            // 1. Pure Obsidian Base
            LinearGradient(
                colors: [
                    Color(red: 0.02, green: 0.03, blue: 0.05),
                    Color(red: 0.04, green: 0.06, blue: 0.09)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // 2. Ambient Theme Glow Orb (top-right, matching GlassPageSurface)
            RadialGradient(
                colors: [
                    primary.opacity(0.32),
                    secondary.opacity(0.10),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 6,
                endRadius: 170
            )

            // 3. Subtle Bottom-Left Secondary Glow
            RadialGradient(
                colors: [
                    secondary.opacity(0.14),
                    Color.clear
                ],
                center: .bottomLeading,
                startRadius: 4,
                endRadius: 120
            )
        }
    }
}

private struct SpecularGlassBox<Content: View>: View {
    var radius: CGFloat = 14
    var highlighted: Bool = false
    var accentGradient: LinearGradient? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background(
                Group {
                    if highlighted, let grad = accentGradient {
                        grad
                    } else {
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.09),
                                Color.white.opacity(0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(highlighted ? 0.36 : 0.22),
                                Color.white.opacity(0.05)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.85
                    )
            )
    }
}

private struct LiquidPillBadge: View {
    let title: String
    let dotColor: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: 5.5, height: 5.5)
            Text(title)
                .font(.system(size: 9, weight: .heavy))
                .tracking(0.6)
                .foregroundColor(.white.opacity(0.88))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(Color.white.opacity(0.09))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 0.7))
    }
}

private struct GlassKpiTile: View {
    let label: String
    let value: String
    let tint: Color
    var large: Bool = true

    var body: some View {
        SpecularGlassBox(radius: 13) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.58))
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: large ? 18 : 13.5, weight: .heavy))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
        }
    }
}

private extension View {
    @ViewBuilder
    func obsidianLiquidBackground(data: SantiyeWidgetData) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) {
                ObsidianLiquidCanvas(primary: data.primaryColor, secondary: data.secondaryColor)
            }
        } else {
            self.background(
                ObsidianLiquidCanvas(primary: data.primaryColor, secondary: data.secondaryColor)
            )
        }
    }
}

// MARK: - 1. Hızlı Araçlar Widget (Medium — Rapor, CAD, Ay Sonu, İşçiler)

struct HizliAraclarWidget: Widget {
    let kind: String = "HizliAraclarWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SantiyeProvider()) { entry in
            HizliAraclarView(entry: entry)
        }
        .configurationDisplayName("Hızlı Araçlar")
        .description("Günlük rapor, CAD çizim, ay sonu ve işçilere tek dokunuşla ulaşın.")
        .supportedFamilies([.systemMedium])
    }
}

private struct HizliAraclarView: View {
    let entry: SantiyeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                LiquidPillBadge(title: "HIZLI ARAÇLAR", dotColor: entry.data.secondaryColor)
                Spacer()
                Text(entry.data.teamName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.65))
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                toolTile(
                    url: "santiyeapp://widget/quick-report",
                    icon: "doc.badge.plus",
                    title: "Rapor",
                    highlighted: true
                )
                toolTile(
                    url: "santiyeapp://widget/cad",
                    icon: "ruler.fill",
                    title: "CAD",
                    highlighted: false
                )
                toolTile(
                    url: "santiyeapp://widget/month-summary",
                    icon: "chart.bar.fill",
                    title: "Ay Sonu",
                    highlighted: false
                )
                toolTile(
                    url: "santiyeapp://widget/workers",
                    icon: "person.3.fill",
                    title: entry.data.workerCount > 0 ? "İşçi (\(entry.data.workerCount))" : "İşçiler",
                    highlighted: false
                )
            }
        }
        .padding(14)
        .obsidianLiquidBackground(data: entry.data)
    }

    private func toolTile(url: String, icon: String, title: String, highlighted: Bool) -> some View {
        Link(destination: URL(string: url)!) {
            SpecularGlassBox(
                radius: 14,
                highlighted: highlighted,
                accentGradient: entry.data.accentGradient
            ) {
                VStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(highlighted ? .white : entry.data.secondaryColor)
                    Text(title)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 10)
                .padding(.horizontal, 4)
            }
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
            LiquidPillBadge(title: "GÜNLÜK RAPOR", dotColor: entry.data.secondaryColor)

            Spacer(minLength: 2)

            Text(entry.data.todayLabel)
                .font(.system(size: 15.5, weight: .heavy))
                .foregroundColor(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.82)

            Text("\(entry.data.siteCount) şantiye • \(entry.data.workerCount) personel")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.62))
                .lineLimit(1)

            Spacer(minLength: 4)

            SpecularGlassBox(radius: 12, highlighted: true, accentGradient: entry.data.accentGradient) {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 12.5, weight: .bold))
                    Text("Hemen Rapor Gir")
                        .font(.system(size: 11, weight: .heavy))
                        .lineLimit(1)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
        }
        .padding(14)
        .widgetURL(URL(string: "santiyeapp://widget/quick-report"))
        .obsidianLiquidBackground(data: entry.data)
    }
}

// MARK: - 3. CAD / DWG Çizim Widget (Small & Medium)

struct CadWidget: Widget {
    let kind: String = "CadWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SantiyeProvider()) { entry in
            CadWidgetView(entry: entry)
        }
        .configurationDisplayName("CAD / DWG Çizim")
        .description("DWG projelerini açın, katman ve ölçü kontrolü yapın.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct CadWidgetView: View {
    let entry: SantiyeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                LiquidPillBadge(title: "CAD / DWG", dotColor: entry.data.secondaryColor)
                Spacer()
                Image(systemName: "square.3.layers.3d")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(entry.data.secondaryColor)
            }

            Spacer(minLength: 2)

            Text("Proje Çiz & İncele")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Text("DWG aç, katman ve ölçü kontrol et")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white.opacity(0.60))
                .lineLimit(1)

            Spacer(minLength: 4)

            SpecularGlassBox(radius: 12, highlighted: true, accentGradient: entry.data.accentGradient) {
                HStack(spacing: 5) {
                    Image(systemName: "ruler.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("CAD Ekranını Aç")
                        .font(.system(size: 11, weight: .heavy))
                        .lineLimit(1)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
        }
        .padding(14)
        .widgetURL(URL(string: "santiyeapp://widget/cad"))
        .obsidianLiquidBackground(data: entry.data)
    }
}

// MARK: - 4. Ay Sonu Raporu Widget (Medium)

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
                LiquidPillBadge(title: "AY SONU RAPORU", dotColor: entry.data.secondaryColor)
                Spacer()
                Text(entry.data.monthLabel)
                    .font(.system(size: 12.5, weight: .heavy))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                GlassKpiTile(
                    label: "Toplam Ödeme",
                    value: entry.data.paymentTotal,
                    tint: entry.data.secondaryColor,
                    large: false
                )
                GlassKpiTile(
                    label: "Toplam Masraf",
                    value: entry.data.expenseTotal,
                    tint: entry.data.secondaryColor,
                    large: false
                )
            }

            SpecularGlassBox(radius: 11) {
                HStack {
                    Text("\(entry.data.reportDays) gün • \(entry.data.workerCount) personel • \(entry.data.siteCount) şantiye")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.white.opacity(0.84))
                        .lineLimit(1)
                    Spacer()
                    Text("Detay ›")
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundColor(entry.data.secondaryColor)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
            }
        }
        .padding(14)
        .widgetURL(URL(string: "santiyeapp://widget/month-summary"))
        .obsidianLiquidBackground(data: entry.data)
    }
}

// MARK: - 5. Kontrol Merkezi — Hepsi Bir Arada Widget (Large)

struct KontrolMerkeziWidget: Widget {
    let kind: String = "KontrolMerkeziWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SantiyeProvider()) { entry in
            KontrolMerkeziView(entry: entry)
        }
        .configurationDisplayName("Kontrol Merkezi (Tümü)")
        .description("Ay sonu özeti, günlük rapor, CAD ve hızlı araçlar tek ekranda.")
        .supportedFamilies([.systemLarge])
    }
}

private struct KontrolMerkeziView: View {
    let entry: SantiyeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                LiquidPillBadge(title: "KONTROL MERKEZİ", dotColor: entry.data.secondaryColor)
                Spacer()
                Text(entry.data.todayLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.65))
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.data.teamName)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(entry.data.secondaryColor)
                    .lineLimit(1)
                Text(entry.data.monthLabel)
                    .font(.system(size: 21, weight: .heavy))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                GlassKpiTile(label: "Rapor Günü", value: "\(entry.data.reportDays)", tint: entry.data.secondaryColor)
                GlassKpiTile(label: "Personel / Şantiye", value: "\(entry.data.workerCount) / \(entry.data.siteCount)", tint: entry.data.secondaryColor)
            }

            HStack(spacing: 8) {
                GlassKpiTile(label: "Ay Ödemesi", value: entry.data.paymentTotal, tint: entry.data.secondaryColor, large: false)
                GlassKpiTile(label: "Ay Masrafı", value: entry.data.expenseTotal, tint: entry.data.secondaryColor, large: false)
            }

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Link(destination: URL(string: "santiyeapp://widget/quick-report")!) {
                    SpecularGlassBox(radius: 12, highlighted: true, accentGradient: entry.data.accentGradient) {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("Rapor")
                                .font(.system(size: 11, weight: .heavy))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                }

                compactLink(url: "santiyeapp://widget/cad", icon: "ruler.fill", label: "CAD")
                compactLink(url: "santiyeapp://widget/month-summary", icon: "chart.bar.fill", label: "Ay Sonu")
                compactLink(url: "santiyeapp://widget/workers", icon: "person.3.fill", label: "İşçi")
            }
        }
        .padding(16)
        .obsidianLiquidBackground(data: entry.data)
    }

    private func compactLink(url: String, icon: String, label: String) -> some View {
        Link(destination: URL(string: url)!) {
            SpecularGlassBox(radius: 12) {
                HStack(spacing: 4) {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(entry.data.secondaryColor)
                    Text(label)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 10)
            }
        }
    }
}
