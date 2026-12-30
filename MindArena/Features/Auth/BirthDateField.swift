//
//  BirthDateField.swift
//  MindArena
//

import SwiftUI

// Asks for the date of birth when making an account. It looks like the text fields and
// opens the iOS date wheel. The date stays nil until the user taps Done.
struct BirthDateField: View {
    @Binding var date: Date?
    @State private var showPicker = false

    private var isTooYoung: Bool { date != nil && !AgeRule.isOldEnough(date) }
    private var dateText: String? { date?.formatted(date: .long, time: .omitted) }

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            Text("Date of birth")
                .font(MAFont.caption.weight(.medium))
                .foregroundStyle(Color.ma.textMuted)
                .accessibilityHidden(true)

            Button { showPicker = true } label: {
                HStack(spacing: MASpacing.sm) {
                    Image(systemName: "calendar")
                        .foregroundStyle(Color.ma.textMuted)
                    Text(dateText ?? "Select your date of birth")
                        // The same grey as the placeholder of a text field.
                        .foregroundStyle(date == nil ? Color(uiColor: .placeholderText) : Color.ma.textPrimary)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, MASpacing.md)
                .frame(minHeight: MASize.input)
                .contentShape(Rectangle())
                .cardSurface(Color.ma.bgSurface, edge: Color.ma.edge)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Date of birth")
            .accessibilityValue(dateText ?? "Not selected")

            if isTooYoung {
                Label(AuthError.tooYoung.localizedDescription, systemImage: "exclamationmark.circle")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textError)
            }
        }
        .sheet(isPresented: $showPicker) {
            BirthDatePicker(date: $date)
        }
    }
}

// The iOS date wheel. Cancel keeps the old date.
struct BirthDatePicker: View {
    @Binding var date: Date?
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Date

    init(date: Binding<Date?>) {
        _date = date
        _picked = State(initialValue: date.wrappedValue ?? AgeRule.pickerStart)
    }

    var body: some View {
        NavigationStack {
            DatePicker("Date of birth", selection: $picked,
                       in: AgeRule.earliest...Date.now, displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Date of birth")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            date = picked
                            dismiss()
                        }
                    }
                }
        }
        .presentationDetents([.height(320), .medium])
    }
}

#Preview("Date of birth") {
    @Previewable @State var empty: Date?
    @Previewable @State var filled: Date? = AgeRule.pickerStart
    @Previewable @State var tooYoung: Date? = .now
    @Previewable @State var email = ""
    VStack(spacing: MASpacing.lg) {
        MATextField(title: "Email", text: $email, placeholder: "you@example.com", icon: "envelope")
        BirthDateField(date: $empty)
        BirthDateField(date: $filled)
        BirthDateField(date: $tooYoung)
    }
    .padding()
    .maScreenBackground()
}

#Preview("Date wheel") {
    @Previewable @State var date: Date?
    Color.ma.bgBase
        .sheet(isPresented: .constant(true)) { BirthDatePicker(date: $date) }
}
