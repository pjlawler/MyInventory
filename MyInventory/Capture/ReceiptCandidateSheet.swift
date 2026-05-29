import SwiftUI

struct ReceiptCandidateSheet: View {
    @Environment(\.dismiss) private var dismiss
    let candidate: ReceiptCandidate
    let currencyCode: String
    let onApply: (ReceiptCandidate) -> Void

    @State private var applyVendor: Bool = true
    @State private var applyDate: Bool = true
    @State private var applyPrice: Bool = true

    var body: some View {
        NavigationStack {
            Form {
                if !candidate.hasAnything {
                    Section {
                        ContentUnavailableView(
                            "Nothing detected",
                            systemImage: "text.viewfinder",
                            description: Text("We couldn't recognize vendor, date, or total on this receipt. Try a clearer photo.")
                        )
                    }
                } else {
                    Section("Detected") {
                        if let vendor = candidate.vendor {
                            Toggle(isOn: $applyVendor) {
                                detectedRow(label: "Vendor", value: vendor)
                            }
                        }
                        if let date = candidate.purchaseDate {
                            Toggle(isOn: $applyDate) {
                                detectedRow(
                                    label: "Purchase date",
                                    value: date.formatted(date: .abbreviated, time: .omitted)
                                )
                            }
                        }
                        if let price = candidate.totalPrice {
                            Toggle(isOn: $applyPrice) {
                                detectedRow(
                                    label: "Purchase price",
                                    value: price.formatted(.currency(code: currencyCode))
                                )
                            }
                        }
                    }

                    Section {
                        Text("Detection is approximate — review the values before applying.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Receipt Details")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { apply() }
                        .disabled(!canApply)
                }
            }
        }
    }

    private var canApply: Bool {
        guard candidate.hasAnything else { return false }
        return (applyVendor && candidate.vendor != nil)
            || (applyDate && candidate.purchaseDate != nil)
            || (applyPrice && candidate.totalPrice != nil)
    }

    private func detectedRow(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.body)
        }
    }

    private func apply() {
        var applied = ReceiptCandidate()
        if applyVendor { applied.vendor = candidate.vendor }
        if applyDate { applied.purchaseDate = candidate.purchaseDate }
        if applyPrice { applied.totalPrice = candidate.totalPrice }
        onApply(applied)
        dismiss()
    }
}
