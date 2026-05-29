import SwiftUI
import SwiftData

struct AppraisalDetailView: View {
    @Bindable var item: Item
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var isAppraising = false
    @State private var appraisalError: String?

    var body: some View {
        NavigationStack {
            Group {
                if item.hasAppraisal {
                    populatedAppraisal
                } else {
                    emptyState
                }
            }
            .navigationTitle("AI Appraisal")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert(
                "Appraisal Error",
                isPresented: Binding(
                    get: { appraisalError != nil },
                    set: { if !$0 { appraisalError = nil } }
                )
            ) {
                Button("OK", role: .cancel) { appraisalError = nil }
            } message: {
                Text(appraisalError ?? "")
            }
        }
    }

    private var populatedAppraisal: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    valueCard(title: "Est. Value", amount: item.appraisalEstimatedValue)
                    valueCard(title: "Est. Replacement", amount: item.appraisalReplacementValue)
                }
                if let date = item.appraisalDate {
                    Text("Appraised \(date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if !item.appraisalSummary.isEmpty {
                    MarkdownText(markdown: item.appraisalSummary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                actionButton(label: "Update Appraisal", icon: "arrow.clockwise")
                    .padding(.top, 8)
            }
            .padding()
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Appraisal Yet", systemImage: "sparkles")
        } description: {
            Text("Estimate this item's current and replacement value using AI, grounded in current market data.")
        } actions: {
            actionButton(label: "Appraise with AI", icon: "sparkles")
        }
    }

    private func actionButton(label: String, icon: String) -> some View {
        Button {
            runAppraisal()
        } label: {
            HStack {
                if isAppraising {
                    ProgressView()
                    Text("Appraising…")
                } else {
                    Image(systemName: icon)
                    Text(label)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(isAppraising)
    }

    private var appraisalCurrency: String {
        item.appraisalCurrencyCode.isEmpty ? item.currencyCode : item.appraisalCurrencyCode
    }

    private func valueCard(title: String, amount: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(amount, format: .currency(code: appraisalCurrency))
                .font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private func runAppraisal() {
        isAppraising = true
        Task {
            do {
                let result = try await AppraisalService.appraise(item)
                await MainActor.run {
                    item.appraisalEstimatedValue = result.estimatedValue
                    item.appraisalReplacementValue = result.replacementValue
                    item.appraisalCurrencyCode = result.currency
                    item.appraisalSummary = result.summary
                    item.appraisalDate = Date()
                    item.updatedAt = Date()
                    try? modelContext.save()
                    isAppraising = false
                }
            } catch {
                await MainActor.run {
                    appraisalError = error.localizedDescription
                    isAppraising = false
                }
            }
        }
    }
}
