import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject var store: Store

    @State private var newName = ""
    @State private var showImport = false
    @State private var importText = ""
    @State private var toast: String?

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 14) {
                    PageHeader(title: "设置", subtitle: "数据只存在这台手机上")
                        .padding(.top, 6)

                    hpdCard
                    workersCard
                    backupCard
                    aboutCard
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showImport) {
            importSheet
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
                roundButton("minus") {
                    store.setHPD(max(1, store.data.hpd - 0.5))
                }
                roundButton("plus") {
                    store.setHPD(min(24, store.data.hpd + 0.5))
                }
                Spacer()
                Text("半天按 \(Fmt.days(store.data.hpd / 2)) 小时计")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.inkSoft)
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
                Text("\(store.data.workers.count) 人")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.inkSoft)
            }

            ForEach(store.data.workers) { w in
                HStack(spacing: 10) {
                    Text(w.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.ink)

                    Spacer()

                    Text(w.wage != nil ? "\(Fmt.money(w.wage ?? 0)) 元/天" : "未设日薪")
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.inkSoft)

                    Button {
                        store.removeWorker(w.id)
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
    }

    // MARK: 备份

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

            Text("换手机、重装 App 前先导出一份。备份文件与网页版通用。")
                .font(.system(size: 12))
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                ShareLink(item: store.exportJSON(), subject: Text("记工本备份")) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                        Text("导出")
                    }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .glassCard(cornerRadius: 16)

                Button {
                    importText = UIPasteboard.general.string ?? ""
                    showImport = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down")
                        Text("恢复")
                    }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .glassCard(cornerRadius: 16)
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private var importSheet: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.97), Color(white: 0.92)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Text("粘贴备份内容")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.ink)
                    .padding(.top, 22)

                TextEditor(text: $importText)
                    .font(.system(size: 12, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .frame(height: 240)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white.opacity(0.6))
                    )

                HStack(spacing: 10) {
                    Button {
                        showImport = false
                    } label: {
                        Text("取消")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Palette.inkSoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                    }
                    .buttonStyle(.plain)
                    .glassCard(cornerRadius: 16)

                    Button {
                        if store.importJSON(importText) {
                            showImport = false
                            flash("已恢复")
                        } else {
                            flash("格式不对，恢复失败")
                        }
                    } label: {
                        Text("恢复")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Capsule().fill(Palette.accent))
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
        }
        .presentationDetents([.height(460)])
    }

    private var aboutCard: some View {
        HStack {
            Text("记工本")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.inkSoft)
            Spacer()
            Text("v2.0 · iOS 27")
                .font(.system(size: 12))
                .foregroundStyle(Palette.inkSoft)
        }
        .padding(.horizontal, 4)
    }

    private func flash(_ msg: String) {
        withAnimation { toast = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation { toast = nil }
        }
    }
}
