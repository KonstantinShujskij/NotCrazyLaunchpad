import SwiftUI

/// Поисковая строка по центру верха панели.
/// Слева — иконка-лупа (визуально), справа — кнопка очистки если есть текст.
struct SearchBarView: View {
    @Binding var text: String
    var onSubmit: () -> Void

    @ObservedObject private var loc = LocalizationManager.shared
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            TextField(loc.t("search.placeholder"), text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($isFocused)
                .onSubmit(onSubmit)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(.vertical, 4)
        .onAppear {
            // С небольшой задержкой — чтобы окно успело стать ключевым.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isFocused = true
            }
        }
    }
}
