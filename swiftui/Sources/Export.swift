import SwiftUI
import UIKit

// MARK: - 导出相关的数据结构

struct ExportRow: Identifiable {
    let id: String
    let name: String
    let days: Double
    let wage: Double?
}

/// 包一层，方便用 .sheet(item:) 呈现预览
struct ExportImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

// MARK: - 用于渲染成图片的汇总卡片
//
// 这里刻意不使用 glassEffect / Material：
// ImageRenderer 是离屏渲染，材质层拿不到背后的内容，会渲染成一片灰。
// 所以导出用不透明白底 + 实色文字，保证相册、微信里看到的和屏幕一致。

struct SummaryExportCard: View {
    let rows: [ExportRow]
    let totalDays: Double
    let totalWage: Double?
    let workingCount: Int
    let hpd: Double
    let generated: Date
    let rangeText: String

    private let width: CGFloat = 400

    private let ink = Color(red: 0.09, green: 0.11, blue: 0.17)
    private let inkSoft = Color(red: 0.38, green: 0.42, blue: 0.51)
    private let accent = Color(red: 0.15, green: 0.39, blue: 0.92)
    private let accent2 = Color(red: 0.35, green: 0.62, blue: 1.00)
    private let green = Color(red: 0.13, green: 0.64, blue: 0.38)

    var body: some View {
        VStack(spacing: 0) {
            header
            totals
            tableHeader
            ForEach(rows) { row in
                rowView(row)
            }
            footer
        }
        .frame(width: width)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    // MARK: 头部

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(
                        LinearGradient(colors: [accent, accent2],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing)
                    )
                    .frame(width: 44, height: 44)
                Image(systemName: "checkmark")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Color.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("记工汇总")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(ink)
                Text(rangeText)
                    .font(.system(size: 11))
                    .foregroundStyle(inkSoft)
            }

            Spacer(minLength: 8)

            Text("\(rows.count) 人")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(accent.opacity(0.10)))
        }
        .padding(.horizontal, 22)
        .padding(.top, 24)
        .padding(.bottom, 18)
    }

    // MARK: 合计

    private var totals: some View {
        HStack(spacing: 0) {
            totalBlock(title: "工时合计", value: Fmt.duration(days: totalDays, hpd: hpd), unit: "", tint: accent)

            Rectangle()
                .fill(ink.opacity(0.08))
                .frame(width: 1, height: 34)

            if let w = totalWage {
                totalBlock(title: "工资合计", value: Fmt.money(w), unit: "元", tint: green)
            } else {
                totalBlock(title: "出勤人数", value: "\(workingCount)", unit: "人", tint: green)
            }
        }
        .padding(.vertical, 15)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(red: 0.96, green: 0.97, blue: 1.00))
        )
        .padding(.horizontal, 18)
    }

    private func totalBlock(title: String, value: String, unit: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(inkSoft)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(inkSoft)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 表头与行

    private var tableHeader: some View {
        HStack(spacing: 8) {
            Text("姓名")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("工时")
                .frame(width: 88, alignment: .trailing)
            if totalWage != nil {
                Text("工资")
                    .frame(width: 84, alignment: .trailing)
            }
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(inkSoft)
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 6)
    }

    private func rowView(_ row: ExportRow) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(row.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(Fmt.duration(days: row.days, hpd: hpd))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(row.days > 0 ? accent : inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 88, alignment: .trailing)

                if totalWage != nil {
                    Text(row.wage.map { Fmt.money($0) + " 元" } ?? "—")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(row.wage != nil ? green : inkSoft.opacity(0.5))
                        .frame(width: 84, alignment: .trailing)
                }
            }
            .padding(.vertical, 11)
            .padding(.horizontal, 22)

            Rectangle()
                .fill(ink.opacity(0.06))
                .frame(height: 1)
                .padding(.horizontal, 22)
        }
    }

    // MARK: 页脚

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(ink.opacity(0.06))
                .frame(height: 1)
                .padding(.horizontal, 22)

            HStack {
                Text("记工本")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(inkSoft)
                Spacer()
                Text("一天按 \(Fmt.days(hpd)) 小时折算 · 导出于 \(stamp)")
                    .font(.system(size: 10))
                    .foregroundStyle(inkSoft)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
    }

    private var stamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: generated)
    }
}

// MARK: - 导出预览
//
// 图片先在这里看，再决定「保存到相册」还是「分享」。
// 分享用的是系统活动面板，装了微信就会有微信入口。

struct ImagePreviewSheet: View {
    let image: UIImage

    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false
    @State private var toast: String?

    var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.08, blue: 0.11).ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("导出预览")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.white)
                        Text("可保存到相册，或从分享面板发给微信")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.white.opacity(0.45))
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.85))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 8)

                ScrollView {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                        )
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                }

                HStack(spacing: 10) {
                    Button { saveToAlbum() } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.down")
                            Text("保存到相册")
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                    }
                    .buttonStyle(.plain)

                    Button { showShare = true } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "square.and.arrow.up")
                            Text("分享")
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Palette.accent))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 10)
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    Text(toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.black.opacity(0.62)))
                        .padding(.bottom, 96)
                        .transition(.opacity)
                }
            }
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: [image])
        }
    }

    private func saveToAlbum() {
        PhotoSaver.shared.save(image) { ok in
            withAnimation {
                toast = ok ? "已保存到相册" : "保存失败，检查相册权限"
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
                withAnimation { toast = nil }
            }
        }
    }
}

// MARK: - 系统分享面板

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - 保存到相册
//
// 用 UIKit 的 UIImageWriteToSavedPhotosAlbum，不额外链接 Photos.framework，
// 构建脚本不用改。回调固定回到主线程。

final class PhotoSaver: NSObject {
    static let shared = PhotoSaver()

    private var completion: ((Bool) -> Void)?

    func save(_ image: UIImage, completion: @escaping (Bool) -> Void) {
        self.completion = completion
        UIImageWriteToSavedPhotosAlbum(
            image,
            self,
            #selector(image(_:didFinishSavingWithError:contextInfo:)),
            nil
        )
    }

    @objc private func image(_ image: UIImage,
                             didFinishSavingWithError error: Error?,
                             contextInfo: UnsafeMutableRawPointer?) {
        let ok = (error == nil)
        completion?(ok)
        completion = nil
    }
}
