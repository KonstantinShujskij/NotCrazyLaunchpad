import SwiftUI

/// Маленькое окошко-sheet для ввода имени новой категории.
struct NewCategorySheet: View {
    var onCreate: (String) -> Void
    var onCancel: () -> Void

    @ObservedObject private var loc = LocalizationManager.shared
    @State private var name: String = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(loc.t("newCategory.title"))
                .font(.system(size: 15, weight: .semibold))

            TextField(loc.t("newCategory.name"), text: $name)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(submit)

            HStack {
                Spacer()
                Button(loc.t("common.cancel"), role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(loc.t("common.create"), action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 320)
        .onAppear { focused = true }
    }

    private func submit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onCreate(trimmed)
    }
}
