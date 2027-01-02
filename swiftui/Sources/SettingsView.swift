import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var store: Store

    @State private var newName = ""
    @State private var toast: String?

    // 工人编辑
    @State private var editID: String?
    @State private var editName = ""
    @State private var editRate = ""
    @State private var pendingDelete: Worker?

    // 从文件恢复
    @StateObject private var filePicker = FilePickerCoordinator()

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 14) {
                    PageHeader(title: "设置", subtitle: "数据只存在这台手机上")
                        .padding(.top, 6)

                    hpdCard
                    workersCard
                    iCloudCard
                    backupCard
                    aboutCard
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .glassCard(cornerRadius: 16)
                    .padding(.bottom, 100)
                    .transition(.opacity)
            }
        }
        .alert("编辑工人", isPresented: editingAlert) {
            TextField("姓名", text: $editName)
            TextField("日薪（元/天）", text: $editRate)
            Button("取消", role: .cancel) { editID = nil }
            Button("保存") { saveWorker() }
        } message: {
            Text("日薪不填就只统计工时")
        }
    }

    private var editingAlert: Binding<Bool> {
        Binding(get: { editID != nil },
                set: { if !$0 { editID = nil } })
    }

    // MARK: 一天算几小时

    private var hpdCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "clock.badge.checkmark")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.accent)
                Text("一天算几小时")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(Fmt.days(store.data.hpd)) 小时")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.accent)
            }

            HStack(spacing: 12) {
                Text("半天按 \(Fmt.days(store.data.hpd / 2)) 小时计")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.inkSoft)
                Spacer()
                roundButton("minus") {
                    store.setHPD(max(1, store.data.hpd - 0.5))
                }
                roundButton("plus") {
                    store.setHPD(min(24, store.data.hpd + 0.5))
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private func roundButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Palette.accent)
                .frame(width: 40, height: 40)
        }
        .buttonStyle(.glass)
    }

    // MARK: 工人

    private var workersCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.accent)
                Text("工人")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Text("\(store.activeWorkers.count) 人")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.inkSoft)
            }

            ForEach(store.activeWorkers) { w in
                HStack(spacing: 6) {
                    Button {
                        editName = w.name
                        editRate = w.hasRate ? Fmt.money(w.rate) : ""
                        editID = w.id
                    } label: {
                        HStack(spacing: 8) {
                            Text(w.name)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Palette.ink)

                            Spacer()

                            Text(w.hasRate ? "\(Fmt.money(w.rate)) 元/天" : "未设日薪")
                                .font(.system(size: 11))
                                .foregroundStyle(Palette.inkSoft)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Palette.inkSoft.opacity(0.6))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        pendingDelete = w
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Palette.rose.opacity(0.8))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 10) {
                TextField("添加工人姓名", text: $newName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        Capsule().fill(Color.white.opacity(0.55))
                    )

                Button {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    store.addWorker(name)
                    newName = ""
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Palette.accent))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
        .alert("删除工人", isPresented: deleteAlertShown, presenting: pendingDelete) { w in
            Button("取消", role: .cancel) { pendingDelete = nil }
            Button("删除", role: .destructive) {
                store.removeWorker(w.id)
                pendingDelete = nil
                flash("已删除 \(w.name)，历史工时保留")
            }
        } message: { w in
            Text("删除后 \(w.name) 不再出现在记工页和工人列表，但历史工时、工资和备注都会保留，往月汇总里仍能看到。")
        }
    }

    private var deleteAlertShown: Binding<Bool> {
        Binding(get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } })
    }

    private func saveWorker() {
        guard let id = editID else { return }
        let name = editName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            editID = nil
            flash("名字不能空着")
            return
        }
        let rate = Double(editRate.replacingOccurrences(of: "，", with: ".")) ?? 0
        store.setName(name, for: id)
        store.setRate(max(0, rate), for: id)
        editID = nil
        flash("已保存")
    }

    // MARK: iCloud 自动同步

    private var iCloudCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "icloud.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.accent)
                Text("iCloud 自动同步")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.ink)
                Spacer()

                if store.isICloudEnabled {
                    Button {
                        store.disableICloud()
                        flash("已关闭 iCloud 同步")
                    } label: {
                        Text("关闭")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Palette.inkSoft)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.6)))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        chooseFolder()
                    } label: {
                        Text("开启")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Palette.accent))
                    }
                    .buttonStyle(.plain)
                }
            }

            if store.isICloudEnabled {
                HStack(spacing: 6) {
                    Circle()
                        .fill(syncColor)
                        .frame(width: 7, height: 7)
                    Text(syncText)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.inkSoft)
                    Spacer()
                    Button("立即同步") { store.syncNow() }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Palette.accent)
                        .buttonStyle(.plain)
                }

                Text("文件夹：\(store.iCloudFolderName ?? "-") · 本机仍保存一份")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.inkSoft)

                if case .needsAuth = store.syncState {
                    Button {
                        chooseFolder()
                    } label: {
                        Text("重新选择文件夹")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(Palette.orange))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text("开启后每次记工都会自动往 iCloud 里写一份，换手机装回来能直接拉取。本机那份仍然保留，作为主数据。")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private var syncText: String {
        switch store.syncState {
        case .off:
            return "未开启"
        case .ok(let d):
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return "已同步 · \(f.string(from: d))"
        case .needsAuth:
            return "授权已失效，需要重新选择文件夹"
        case .failed(let m):
            return "同步失败：\(m)"
        }
    }

    private var syncColor: Color {
        switch store.syncState {
        case .ok:        return Palette.green
        case .needsAuth: return Palette.orange
        case .failed:    return Palette.rose
        case .off:       return Palette.inkSoft
        }
    }

    private func chooseFolder() {
        filePicker.onPick = { url in
            let before = store.data.days.count
            if store.enableICloud(folder: url) {
                let after = store.data.days.count
                flash(after > before ? "已从 iCloud 恢复 \(after) 天记录"
                                     : "已开启自动同步")
            }
        }
        filePicker.pickFolder(from: topViewController())
    }

    // MARK: 备份与恢复

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "externaldrive.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.accent)
                Text("备份与恢复")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.ink)
                Spacer()
            }

            Text("换手机、重装 App 前先导出一份。备份文件与网页版、原生版通用，可以互相导入。")
                .font(.system(size: 12))
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            // ① 导出：分享的是 Documents 里的 json 文件本身，
            //    所以分享面板里能选「存储到文件」放进 iCloud Drive
            ShareLink(item: Store.backupURL, subject: Text("记工本备份")) {
                actionRow(icon: "icloud.and.arrow.up",
                          title: "导出到 iCloud / 文件",
                          note: "选「存储到文件」即可",
                          tint: Palette.accent)
            }
            .buttonStyle(.plain)

            // ② 从文件恢复
            Button {
                filePicker.onPick = { url in importFile(url) }
                filePicker.pickFile(from: topViewController())
            } label: {
                actionRow(icon: "folder",
                          title: "从文件恢复",
                          note: "选之前备份的 json",
                          tint: Palette.ink)
            }
            .buttonStyle(.plain)

            // ③ 从剪贴板恢复（网页版导出的就是一段文字，走这条）
            Button {
                applyRestore(UIPasteboard.general.string)
            } label: {
                actionRow(icon: "doc.on.clipboard",
                          title: "从剪贴板恢复",
                          note: "先复制备份文字",
                          tint: Palette.ink)
            }
            .buttonStyle(.plain)

            Text("每次修改都会自动存一份到 App 里，「文件」App → 我的 iPhone → 记工本 可见。")
                .font(.system(size: 11))
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private func actionRow(icon: String, title: String, note: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(tint)
                Text(note)
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.inkSoft)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Palette.inkSoft.opacity(0.55))
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.5))
        )
        .contentShape(Rectangle())
    }

    // MARK: 恢复实现

    private func importFile(_ url: URL) {
        // asCopy: true 时文件已在沙盒 tmp 里，但 iCloud 上的文件仍可能要求作用域授权
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        guard let d = try? Data(contentsOf: url),
              let s = String(data: d, encoding: .utf8) else {
            flash("这个文件读不出来")
            return
        }
        applyRestore(s)
    }

    private func applyRestore(_ text: String?) {
        guard let t = text, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            flash("剪贴板里没有备份内容")
            return
        }
        if store.importJSON(t) {
            flash("已恢复：\(store.activeWorkers.count) 人，\(store.data.days.count) 天记录")
        } else {
            flash("这个备份不对，检查一下是否完整")
        }
    }

    /// 取当前最上层 VC，用来 present 原生文档选择器
    private func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var vc = scene?.keyWindow?.rootViewController
        while let presented = vc?.presentedViewController {
            vc = presented
        }
        return vc
    }

    // MARK: 关于

    private var aboutCard: some View {
        HStack {
            Text("记工本")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.inkSoft)
            Spacer()
            Text("v3.9 · iOS 27")
                .font(.system(size: 12))
                .foregroundStyle(Palette.inkSoft)
        }
        .padding(.horizontal, 4)
    }

    private func flash(_ msg: String) {
        withAnimation { toast = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
            withAnimation { toast = nil }
        }
    }
}

// MARK: - 原生文档选择器
//
// 这里刻意不用 SwiftUI 的 .fileImporter。
// 自签名安装的 App 里，fileImporter 点文件没有反应 —— 因为它底层调用
// UIDocumentPickerViewController(forOpeningContentTypes:asCopy:) 时传的是 false（open 模式），
// 而自签名环境只支持 import（拷贝）模式。参考 huami1314/FileImportFix 的结论。
// 所以这里直接构造 asCopy: true 的 picker。

final class FilePickerCoordinator: NSObject, ObservableObject, UIDocumentPickerDelegate {
    var onPick: ((URL) -> Void)?

    func pickFile(from presenter: UIViewController?) {
        guard let presenter else { return }
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.json, .plainText, .text],
            asCopy: true
        )
        picker.delegate = self
        picker.allowsMultipleSelection = false
        presenter.present(picker, animated: true)
    }

    /// 选 iCloud 文件夹用。文件夹不能拷贝进来，只能 open 模式（asCopy: false），
    /// 拿到的是 security-scoped URL，需要把这个授权存成 bookmark 才能跨启动使用。
    func pickFolder(from presenter: UIViewController?) {
        guard let presenter else { return }
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.folder],
            asCopy: false
        )
        picker.delegate = self
        picker.allowsMultipleSelection = false
        presenter.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        guard let u = urls.first else { return }
        onPick?(u)
    }
}
