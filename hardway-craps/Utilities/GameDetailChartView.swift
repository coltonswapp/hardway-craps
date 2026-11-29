//
//  GameDetailChartView.swift
//  hardway-craps
//
//  Created by Colton Swapp on 1/14/26.
//

import Charts
import SwiftUI
import UIKit

struct GameDetailChartView: View {
  private let points: [ChartPoint]
  /// Domain value under scrub/tap (snapped via Chart proxy).
  @ScaledMetric(relativeTo: .subheadline) private var readoutHeight: CGFloat = 58
  @State private var selectedRoll: Int?
  @State private var ruleXInGeometry: CGFloat?
  @State private var scrubPointInGeometry: CGPoint?
  @State private var lockOuterScrollForChart = false
  private let isBlackjack: Bool
  private let lockParentVerticalScrollWhileDragging: ((Bool) -> Void)?

  init(
    balanceHistory: [Int], betSizeHistory: [Int], atmVisitIndices: [Int] = [],
    isBlackjack: Bool = false,
    lockParentVerticalScrollWhileDragging: ((Bool) -> Void)? = nil
  ) {
    self.lockParentVerticalScrollWhileDragging = lockParentVerticalScrollWhileDragging
    self.isBlackjack = isBlackjack
    let count = min(balanceHistory.count, betSizeHistory.count)
    let atmIndicesSet = Set(atmVisitIndices)

    if count == 0 {
      points = [ChartPoint(rollIndex: 0, balance: 0, betSize: 0, isATMVisit: false)]
    } else {
      points = (0..<count).map { index in
        ChartPoint(
          rollIndex: index + 1,
          balance: balanceHistory[index],
          betSize: betSizeHistory[index],
          isATMVisit: atmIndicesSet.contains(index)
        )
      }
    }
  }

  private var rollOrHandLabel: String {
    isBlackjack ? "Hand" : "Roll"
  }

  private var hasCashInfusions: Bool {
    points.contains { $0.isATMVisit }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      selectionCopy(for: selectedPoint)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: readoutHeight, alignment: .topLeading)
      configuredChart
    }
      .padding(.vertical, 8)
      .onChange(of: lockOuterScrollForChart) { _, locked in
        lockParentVerticalScrollWhileDragging?(locked)
      }
      .onDisappear {
        lockOuterScrollForChart = false
        ruleXInGeometry = nil
        scrubPointInGeometry = nil
        lockParentVerticalScrollWhileDragging?(false)
      }
  }

  private var lineChart: some View {
    Chart {
      ForEach(points) { point in
        LineMark(
          x: .value(rollOrHandLabel, point.rollIndex),
          y: .value("Amount", point.balance)
        )
        .foregroundStyle(by: .value("Series", "Balance"))
        .interpolationMethod(.linear)
      }
      ForEach(points) { point in
        LineMark(
          x: .value(rollOrHandLabel, point.rollIndex),
          y: .value("Amount", point.betSize)
        )
        .foregroundStyle(by: .value("Series", "Bet Size"))
        .interpolationMethod(.linear)
      }
      ForEach(points.filter(\.isATMVisit)) { point in
        PointMark(
          x: .value(rollOrHandLabel, point.rollIndex),
          y: .value("Amount", yDomain.upperBound)
        )
        .foregroundStyle(by: .value("Series", "Cash Infusion"))
        .symbol(.circle)
        .symbolSize(50)
      }
      if let selectedPoint = selectedPoint {
        PointMark(
          x: .value(rollOrHandLabel, selectedPoint.rollIndex),
          y: .value("Amount", selectedPoint.balance)
        )
        .foregroundStyle(Color(uiColor: .systemBlue))

        PointMark(
          x: .value(rollOrHandLabel, selectedPoint.rollIndex),
          y: .value("Amount", selectedPoint.betSize)
        )
        .foregroundStyle(Color(uiColor: .systemOrange))
      }
    }
  }

  private var configuredChart: some View {
    chartWithConditionalLegendForegroundScale
      .chartLegend(position: .bottom, alignment: .center)
      .chartXAxis {
        AxisMarks(position: .bottom)
      }
      .chartYAxis {
        AxisMarks(position: .leading)
      }
      .chartYScale(domain: yDomain)
      .chartOverlay { proxy in
        balanceChartOverlay(proxy: proxy)
      }
  }

  @ViewBuilder
  private var chartWithConditionalLegendForegroundScale: some View {
    if hasCashInfusions {
      lineChart
        .chartForegroundStyleScale([
          "Balance": Color(uiColor: .systemBlue),
          "Bet Size": Color(uiColor: .systemOrange),
          "Cash Infusion": Color(uiColor: .systemGreen),
        ])
    } else {
      lineChart
        .chartForegroundStyleScale([
          "Balance": Color(uiColor: .systemBlue),
          "Bet Size": Color(uiColor: .systemOrange),
        ])
    }
  }

  private func balanceChartOverlay(proxy: ChartProxy) -> some View {
    GeometryReader { geometry in
      let plotFrame = geometry[proxy.plotAreaFrame]
      ZStack(alignment: .topLeading) {
        scrubRuleLine(plotFrame: plotFrame)

        ChartPlotScrubLayer(
          plotFrame: plotFrame,
          lockParentScroll: $lockOuterScrollForChart,
          ruleXInGeometry: $ruleXInGeometry,
          scrubPointInGeometry: $scrubPointInGeometry,
          onPlotLocalX: { localX in
            if let roll: Int = proxy.value(atX: localX) {
              selectedRoll = clampRoll(roll)
            }
          },
          onScrubGestureEnded: { selectedRoll = nil },
          onTapFlashEnded: { selectedRoll = nil }
        )
      }
    }
  }

  @ViewBuilder
  private func scrubRuleLine(plotFrame: CGRect) -> some View {
    if let ruleX = ruleXInGeometry {
      Path { path in
        path.move(to: CGPoint(x: ruleX, y: plotFrame.minY))
        path.addLine(to: CGPoint(x: ruleX, y: plotFrame.maxY))
      }
      .stroke(Color(uiColor: .secondaryLabel), style: StrokeStyle(lineWidth: 1, dash: [4]))
    }
  }

  private func selectionCopy(for point: ChartPoint?) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(point.map { "\(rollOrHandLabel) \($0.rollIndex)" } ?? "Balance & bet size")
        .font(.subheadline.weight(.semibold))
      if let point {
        Text("Balance: $\(point.balance)   ·   Bet: $\(point.betSize)")
          .font(.subheadline.monospacedDigit())
      } else {
        Text("Touch and drag to explore")
          .font(.subheadline)
          .foregroundStyle(Color(uiColor: .secondaryLabel))
      }
    }
    .foregroundStyle(Color(uiColor: .label))
    .accessibilityElement(children: .combine)
  }

  private var selectedPoint: ChartPoint? {
    guard let selectedRoll else { return nil }
    return points.first { $0.rollIndex == selectedRoll }
  }

  private var yDomain: ClosedRange<Double> {
    let balanceValues = points.map { Double($0.balance) }
    let betValues = points.map { Double($0.betSize) }
    let minValue = min(balanceValues.min() ?? 0, betValues.min() ?? 0)
    let maxValue = max(balanceValues.max() ?? 0, betValues.max() ?? 0)
    let range = max(maxValue - minValue, 1)
    let paddedMax = maxValue + range * 0.12
    let paddedMin = min(minValue - range * 0.05, 0)
    return paddedMin...paddedMax
  }

  private func clampRoll(_ roll: Int) -> Int {
    let minRoll = points.first?.rollIndex ?? 0
    let maxRoll = points.last?.rollIndex ?? 0
    return min(max(roll, minRoll), maxRoll)
  }
}

private struct ChartPoint: Identifiable {
  let id = UUID()
  let rollIndex: Int
  let balance: Int
  let betSize: Int
  let isATMVisit: Bool
}
