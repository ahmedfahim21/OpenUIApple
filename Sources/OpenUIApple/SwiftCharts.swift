import AppKit
import Charts
import OpenUILang
import SwiftUI

/// The values of a BarChart, LineChart, AreaChart or PieChart, read from its block.
///
/// `values` is either a list of numbers, one per label, or a record of named lists for several series,
/// such as `{Actual: [4, 6], Budget: [5, 5]}`.
struct ChartData: Equatable {
    struct Series: Equatable {
        let name: String
        let values: [Double]
    }

    static let types: Set<String> = ["BarChart", "LineChart", "AreaChart", "PieChart"]

    let type: String
    let labels: [String]
    let series: [Series]

    init(_ block: Block) {
        type = block.type
        labels = block["labels"].array.map(\.text)
        let values = block["values"]
        if case .object(let object) = values.kind {
            series = object.entries.map { Series(name: $0.key, values: $0.value.array.map { $0.number ?? .nan }) }
        } else {
            series = [Series(name: "", values: values.array.map { $0.number ?? .nan })]
        }
    }

    /// Why the chart cannot be drawn, or `nil` when it can.
    var problem: String? {
        if labels.isEmpty { return type + " needs at least one label." }
        if series.isEmpty || series.count > 6 { return type + " needs one to six series." }
        if type == "PieChart" && series.count > 1 { return "PieChart takes one list of values." }
        for line in series {
            if line.values.count != labels.count { return type + " needs one value per label." }
            if line.values.contains(where: { !$0.isFinite }) { return type + " values must be numbers." }
            if type != "LineChart" && line.values.contains(where: { $0 < 0 }) { return type + " values must be zero or more." }
        }
        if type == "PieChart" && series[0].values.reduce(0, +) <= 0 { return "PieChart needs a positive total." }
        return nil
    }

    /// One line per label, used for VoiceOver and as the text form of the chart.
    var lines: [String] {
        labels.indices.map { i in
            let values = series.map { line -> String in
                let value = line.values.indices.contains(i) ? line.values[i].formatted() : "–"
                return line.name.isEmpty ? value : line.name + " " + value
            }
            return labels[i] + "   " + values.joined(separator: " · ")
        }
    }
}

/// A Swift Charts view of one chart block. AppKit hosts it and the PDF draws it as vector graphics.
struct AnswerChart: View {
    struct Point: Identifiable {
        let id: Int
        let label: String
        let series: String
        let value: Double
    }

    let data: ChartData

    private var points: [Point] {
        var next: [Point] = []
        for line in data.series {
            for (i, label) in data.labels.enumerated() where line.values.indices.contains(i) {
                next.append(Point(id: next.count, label: label, series: line.name, value: line.values[i]))
            }
        }
        return next
    }

    private var several: Bool { data.series.count > 1 }

    var body: some View {
        Chart(points) { point in
            mark(point)
        }
        .chartLegend(several || data.type == "PieChart" ? .visible : .hidden)
        .chartYScale(domain: .automatic(includesZero: data.type != "LineChart"))
        .accessibilityLabel(data.lines.joined(separator: ", "))
    }

    @ChartContentBuilder private func mark(_ point: Point) -> some ChartContent {
        switch data.type {
        case "PieChart":
            SectorMark(angle: .value("Value", point.value), innerRadius: .ratio(0.58), angularInset: 1.5)
                .foregroundStyle(by: .value("Label", point.label))
                .cornerRadius(3)
        case "LineChart":
            LineMark(x: .value("Label", point.label), y: .value("Value", point.value))
                .foregroundStyle(by: .value("Series", several ? point.series : " "))
                .symbol(by: .value("Series", several ? point.series : " "))
        case "AreaChart":
            AreaMark(x: .value("Label", point.label), y: .value("Value", point.value))
                .foregroundStyle(by: .value("Series", several ? point.series : " "))
        default:
            if several {
                BarMark(x: .value("Label", point.label), y: .value("Value", point.value))
                    .foregroundStyle(by: .value("Series", point.series))
                    .position(by: .value("Series", point.series))
            } else {
                BarMark(x: .value("Value", point.value), y: .value("Label", point.label))
                    .foregroundStyle(Color.indigo)
                    .annotation(position: .trailing) {
                        Text(point.value.formatted()).font(.caption).foregroundStyle(.secondary)
                    }
            }
        }
    }

    /// Height that fits the chart: horizontal bars grow with their labels.
    var height: CGFloat {
        if data.type == "BarChart" && !several { return CGFloat(max(data.labels.count, 2)) * 30 + 24 }
        return data.type == "PieChart" ? 220 : 200
    }
}

/// Hosts a Swift Charts view in an AppKit row.
final class ChartHost: NSHostingView<AnswerChart> {
    private var fitted: NSLayoutConstraint?

    func update(_ data: ChartData) {
        // The host starts with the first chunk already installed. Size and label it on that pass too.
        if rootView.data != data {
            rootView = AnswerChart(data: data)
        } else if fitted != nil { return }
        setAccessibilityLabel(data.lines.joined(separator: ", "))
        if let fitted { fitted.constant = rootView.height } else {
            fitted = heightAnchor.constraint(equalToConstant: rootView.height)
            fitted?.isActive = true
        }
    }
}
