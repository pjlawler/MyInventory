import SwiftUI

private let pageMargin: CGFloat = 36
private let reportAccent = Color(red: 0.20, green: 0.36, blue: 0.62)

struct ReportCoverPage: View {
    let config: ReportConfig

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(reportAccent)
                .frame(height: 6)

            VStack(alignment: .leading, spacing: 6) {
                Text(config.title)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.black)
                Text(config.type.subtitle)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                if !config.owner.isEmpty {
                    Text("Prepared for: \(config.owner)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.black)
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, pageMargin)
            .padding(.top, 60)

            VStack(alignment: .leading, spacing: 10) {
                Label(config.filterDescription, systemImage: "line.3.horizontal.decrease.circle")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Label(
                    "Generated \(config.generatedAt.formatted(date: .long, time: .shortened))",
                    systemImage: "calendar"
                )
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, pageMargin)
            .padding(.top, 32)

            HStack(spacing: 14) {
                StatCard(label: "Items", value: "\(config.items.count)")
                StatCard(
                    label: "Purchase Total",
                    value: config.purchaseTotal.formatted(.currency(code: config.currencyCode))
                )
                StatCard(
                    label: "Replacement Total",
                    value: config.replacementTotal.formatted(.currency(code: config.currencyCode))
                )
            }
            .padding(.horizontal, pageMargin)
            .padding(.top, 36)

            Spacer()

            HStack {
                Text("MyInventory")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(reportAccent)
                Spacer()
                Text("Page 1")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, pageMargin)
            .padding(.bottom, 24)
        }
        .frame(width: config.pageSize.width, height: config.pageSize.height, alignment: .topLeading)
        .background(Color.white)
    }
}

private struct StatCard: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.black)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.black.opacity(0.12), lineWidth: 1)
        )
    }
}

struct ReportPageHeader: View {
    let title: String
    let pageNumber: Int
    let totalPages: Int

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(reportAccent)
                Spacer()
                Text("Page \(pageNumber) of \(totalPages)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, pageMargin)
            .padding(.top, 28)
            .padding(.bottom, 10)

            Rectangle()
                .fill(Color.black.opacity(0.12))
                .frame(height: 0.5)
                .padding(.horizontal, pageMargin)
        }
    }
}

// MARK: - Full Inventory

struct FullInventoryItemsPage: View {
    let items: [Item]
    let pageNumber: Int
    let totalPages: Int
    let config: ReportConfig

    var body: some View {
        VStack(spacing: 0) {
            ReportPageHeader(title: config.title, pageNumber: pageNumber, totalPages: totalPages)
            VStack(spacing: 10) {
                ForEach(items) { item in
                    FullInventoryCard(item: item, currencyCode: config.currencyCode)
                }
            }
            .padding(.horizontal, pageMargin)
            .padding(.top, 12)
            Spacer(minLength: 0)
        }
        .frame(width: config.pageSize.width, height: config.pageSize.height, alignment: .topLeading)
        .background(Color.white)
    }
}

private struct FullInventoryCard: View {
    let item: Item
    let currencyCode: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ReportPhoto(data: item.heroPhoto?.imageData, size: 110)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.name.isEmpty ? "Untitled Item" : item.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.black)
                    if item.quantity > 1 {
                        Text("× \(item.quantity)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(item.condition.displayName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().stroke(Color.black.opacity(0.15), lineWidth: 0.5)
                        )
                }

                HStack(spacing: 10) {
                    if let category = item.category {
                        FieldLabel(text: category.name)
                    }
                    if let location = item.location {
                        FieldLabel(text: location.name)
                    }
                }

                if !item.itemDescription.isEmpty {
                    Text(item.itemDescription)
                        .font(.system(size: 11))
                        .foregroundStyle(.black.opacity(0.85))
                        .lineLimit(3)
                }

                HStack(spacing: 20) {
                    LabeledValue(label: "Model", value: item.modelNumber)
                    LabeledValue(label: "Serial", value: item.serialNumber)
                    LabeledValue(label: "Vendor", value: item.vendor)
                }

                HStack(spacing: 20) {
                    LabeledValue(
                        label: "Purchased",
                        value: item.purchaseDate?.formatted(date: .abbreviated, time: .omitted) ?? "—"
                    )
                    LabeledValue(
                        label: "Purchase",
                        value: item.purchasePrice.formatted(.currency(code: currencyCode))
                    )
                    LabeledValue(
                        label: "Replacement",
                        value: item.replacementPrice.formatted(.currency(code: currencyCode))
                    )
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.black.opacity(0.12), lineWidth: 1)
        )
    }
}

// MARK: - Insurance

struct InsuranceItemsPage: View {
    let items: [Item]
    let pageNumber: Int
    let totalPages: Int
    let config: ReportConfig

    var body: some View {
        VStack(spacing: 0) {
            ReportPageHeader(title: config.title, pageNumber: pageNumber, totalPages: totalPages)
            insuranceHeader
                .padding(.horizontal, pageMargin)
                .padding(.top, 10)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    InsuranceRow(item: item, currencyCode: config.currencyCode)
                        .background(index.isMultiple(of: 2) ? Color.white : Color.black.opacity(0.03))
                }
            }
            .padding(.horizontal, pageMargin)
            Spacer(minLength: 0)
        }
        .frame(width: config.pageSize.width, height: config.pageSize.height, alignment: .topLeading)
        .background(Color.white)
    }

    private var insuranceHeader: some View {
        HStack(spacing: 8) {
            Text("Item")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Model / Serial")
                .frame(width: 110, alignment: .leading)
            Text("Purchased")
                .frame(width: 70, alignment: .trailing)
            Text("Purchase")
                .frame(width: 70, alignment: .trailing)
            Text("Replacement")
                .frame(width: 80, alignment: .trailing)
        }
        .font(.system(size: 9, weight: .semibold))
        .foregroundStyle(.secondary)
        .padding(.vertical, 6)
        .overlay(
            Rectangle().fill(Color.black.opacity(0.2)).frame(height: 0.5),
            alignment: .bottom
        )
    }
}

private struct InsuranceRow: View {
    let item: Item
    let currencyCode: String

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            ReportPhoto(data: item.heroPhoto?.imageData, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name.isEmpty ? "Untitled Item" : item.name)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                let sub = [item.location?.name, item.category?.name].compactMap { $0 }.joined(separator: " · ")
                if !sub.isEmpty {
                    Text(sub)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 1) {
                if !item.modelNumber.isEmpty {
                    Text(item.modelNumber).font(.system(size: 9, weight: .medium)).lineLimit(1)
                }
                if !item.serialNumber.isEmpty {
                    Text(item.serialNumber).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(width: 110, alignment: .leading)

            Text(item.purchaseDate?.formatted(date: .numeric, time: .omitted) ?? "—")
                .font(.system(size: 10))
                .frame(width: 70, alignment: .trailing)

            Text(item.purchasePrice.formatted(.currency(code: currencyCode)))
                .font(.system(size: 10))
                .frame(width: 70, alignment: .trailing)

            Text(item.replacementPrice.formatted(.currency(code: currencyCode)))
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 80, alignment: .trailing)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
    }
}

// MARK: - Helpers

private struct ReportPhoto: View {
    let data: Data?
    let size: CGFloat

    var body: some View {
        Group {
            if let image = Image(data: data) {
                image.resizable().aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    Color.black.opacity(0.05)
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.black.opacity(0.1), lineWidth: 0.5)
        )
    }
}

private struct FieldLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.black.opacity(0.06), in: Capsule())
    }
}

private struct LabeledValue: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label.uppercased())
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: 10))
                .foregroundStyle(.black)
                .lineLimit(1)
        }
    }
}
