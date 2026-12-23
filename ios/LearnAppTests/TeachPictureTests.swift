import CoreGraphics
import Foundation
import Models
import Testing
@testable import LearnApp

private func step(_ picture: String) throws -> TeachStep {
    let json = #"{ "id": "tc_u01_0001", "type": "teachCard", "unitId": "u01", "payload": { "title": "T", "body": "B.", "steps": [{ "text": "A.", "# + picture + "}] } }"
    return try #require(ContentLibrary.decoder().decode(TeachCard.self, from: Data(json.utf8)).payload.steps.first)
}

struct TeachPictureDecodingTests {
    @Test func decodesADiagram() throws {
        let picture = try step(#""diagram": { "nodes": [{ "id": "a", "kind": "client", "label": "Phone" }, { "id": "b", "kind": "server", "label": "Server" }], "rows": [["a"], ["b"]], "links": [{ "from": "a", "to": "b" }], "active": ["b"] }"#).visual
        guard case .diagram(let diagram) = picture else {
            Issue.record("Expected a diagram")
            return
        }
        #expect(diagram.nodes.map(\.label) == ["Phone", "Server"])
        #expect(diagram.active == ["b"])
    }

    @Test func decodesASequence() throws {
        let picture = try step(#""sequence": { "actors": ["Browser", "Server"], "messages": [{ "from": 0, "to": 1, "text": "GET /" }], "active": 0 }"#).visual
        #expect(picture == .sequence(TeachSequence(actors: ["Browser", "Server"], messages: [.init(from: 0, to: 1, text: "GET /")], active: 0)))
    }

    @Test func decodesAChartWithItsHighlight() throws {
        let picture = try step(#""chart": { "kind": "bar", "title": "T", "labels": ["a", "b"], "series": [{ "values": [1, 2.5] }], "basis": "example" }, "highlight": [1]"#).visual
        let chart = TeachChart(kind: .bar, title: "T", labels: ["a", "b"], series: [.init(values: [1, 2.5])], basis: .example)
        #expect(picture == .chart(chart, highlighted: [1]))
    }

    @Test func decodesALoop() throws {
        #expect(try step(#""flow": { "items": ["a", "b"], "loop": true }"#).visual == .flow(TeachStep.Flow(items: ["a", "b"], loop: true)))
    }

    @Test func decodesAScene() throws {
        let picture = try step(#""scene": { "parts": [{ "id": "a", "kind": "client", "label": "Browser", "address": "shop.com" }, { "id": "b", "kind": "server", "label": "Server" }], "rows": [["a"], ["b"]], "messages": [{ "from": "a", "to": "b", "text": "GET /mugs", "code": true }], "active": ["b"] }"#).visual
        guard case .scene(let scene) = picture else {
            Issue.record("Expected a scene")
            return
        }
        #expect(scene.parts.first?.address == "shop.com")
        #expect(scene.messages == [.init(from: "a", to: "b", text: "GET /mugs", code: true)])
        #expect(scene.active == ["b"])
    }

    @Test func decodesAMap() throws {
        let picture = try step(#""map": { "places": [{ "name": "Paris", "latitude": 48.86, "longitude": 2.35 }], "active": 0 }"#).visual
        #expect(picture == .map(TeachMap(places: [.init(name: "Paris", latitude: 48.86, longitude: 2.35)], active: 0)))
    }

    @Test(arguments: [
        #""map": { "places": [] }"#,
        #""map": { "places": [{ "name": "South Pole", "latitude": -90, "longitude": 0 }] }"#,
        #""map": { "places": [{ "name": "Paris", "latitude": 48.86, "longitude": 2.35 }], "trip": { "from": 0, "to": 0 } }"#,
        #""map": { "places": [{ "name": "Paris", "latitude": 48.86, "longitude": 2.35 }], "active": 1 }"#,
        #""scene": { "parts": [{ "id": "a", "kind": "server", "label": "A" }, { "id": "b", "kind": "server", "label": "B" }], "rows": [["a"]] }"#,
        #""scene": { "parts": [{ "id": "a", "kind": "server", "label": "A" }, { "id": "b", "kind": "server", "label": "B" }], "rows": [["a", "b"]], "messages": [{ "from": "a", "to": "b", "text": "Hi" }] }"#,
        #""scene": { "parts": [{ "id": "a", "kind": "server", "label": "A" }, { "id": "b", "kind": "server", "label": "B" }], "rows": [["a"], ["b"]], "messages": [{ "from": "a", "to": "b" }] }"#,
        #""scene": { "parts": [{ "id": "a", "kind": "server", "label": "A" }, { "id": "b", "kind": "server", "label": "B" }], "rows": [["a"], ["b"]], "active": ["c"] }"#,
        #""scene": { "parts": [{ "id": "a", "kind": "server", "label": "A", "items": [{ "label": "x" }], "marked": 1 }, { "id": "b", "kind": "server", "label": "B" }], "rows": [["a"], ["b"]] }"#,
        #""scene": { "parts": [{ "id": "a", "kind": "server", "label": "A", "button": "Buy" }, { "id": "b", "kind": "server", "label": "B" }], "rows": [["a"], ["b"]] }"#,
        #""diagram": { "nodes": [{ "id": "a", "label": "A" }, { "id": "b", "label": "B" }], "rows": [["a"]], "links": [] }"#,
        #""diagram": { "nodes": [{ "id": "a", "label": "A" }, { "id": "b", "label": "B" }], "rows": [["a", "b"]], "links": [{ "from": "a", "to": "c" }] }"#,
        #""sequence": { "actors": ["A", "B"], "messages": [{ "from": 0, "to": 2, "text": "Hi" }] }"#,
        #""sequence": { "actors": ["A", "B"], "messages": [{ "from": 0, "to": 1, "text": "Hi" }], "active": 1 }"#,
        #""chart": { "kind": "bar", "title": "T", "labels": ["a", "b"], "series": [{ "values": [1] }], "basis": "example" }"#,
        #""chart": { "kind": "bar", "title": "T", "labels": ["a", "b"], "series": [{ "values": [1, 2] }], "basis": "source" }"#,
        #""chart": { "kind": "bar", "title": "T", "labels": ["a", "b"], "series": [{ "values": [1, 2] }], "basis": "calculated" }"#,
        #""chart": { "kind": "bar", "title": "T", "labels": ["a", "b"], "series": [{ "values": [0, 0] }], "basis": "example" }"#,
        #""chart": { "kind": "bar", "title": "T", "labels": ["a", "b"], "series": [{ "values": [1, 2] }], "basis": "example" }, "highlight": [2]"#,
        #""chart": { "kind": "bar", "title": "T", "labels": ["a", "b"], "series": [{ "values": [1, 2] }], "basis": "example" }, "code": ["a"]"#,
    ])
    func rejectsBrokenPictures(picture: String) {
        #expect(throws: DecodingError.self) { try step(picture) }
    }

    @Test func thePreviewCardIsValid() throws {
        let card = TeachPicturePreviewData.card
        #expect(try ContentLibrary.decoder().decode(TeachCard.self, from: JSONEncoder().encode(card)) == card)
    }
}

struct TeachSceneRouteTests {
    private func route(_ from: String, _ to: String, rows: [[String]]) -> TeachScene.Route? {
        let parts = rows.joined().map { TeachScene.Part(id: $0, kind: NodeKind(rawValue: "server"), label: $0) }
        return TeachScene(parts: parts, rows: rows).route(of: .init(from: from, to: to))
    }

    @Test func messagesMoveBetweenNeighbors() {
        let square = [["a", "b"], ["c", "d"]]
        #expect(route("b", "a", rows: square) == .across(row: 0))
        #expect(route("d", "b", rows: square) == .down(row: 0, column: 1))
        #expect(route("a", "d", rows: square) == nil)
        #expect(route("a", "a", rows: square) == nil)
    }

    @Test func aPartAloneInItsRowReachesBothColumns() {
        #expect(route("a", "c", rows: [["a"], ["b", "c"]]) == .down(row: 0, column: 1))
        #expect(route("b", "a", rows: [["a"], ["b"]]) == .down(row: 0, column: nil))
        #expect(route("a", "c", rows: [["a"], ["b"], ["c"]]) == nil)
    }
}

struct TeachMapTests {
    private let paris = TeachMap.Place(name: "Paris", latitude: 48.86, longitude: 2.35)
    private let sydney = TeachMap.Place(name: "Sydney", latitude: -33.87, longitude: 151.21)

    @Test func measuresTheShortestWay() throws {
        let kilometers = try #require(TeachMap(places: [paris, sydney], trip: .init(from: 0, to: 1)).kilometers)
        #expect(abs(kilometers - 16_960) < 20)
        #expect(TeachMap(places: [paris, sydney]).kilometers == nil)
    }

    @Test func thePathStartsAndEndsAtThePlaces() throws {
        let path = TeachMap(places: [paris, sydney], trip: .init(from: 0, to: 1)).path(points: 5)
        #expect(path.count == 5)
        let (first, last) = (try #require(path.first), try #require(path.last))
        for (point, place) in [(first, paris), (last, sydney)] {
            #expect(abs(point.latitude - place.latitude) < 0.001)
            #expect(abs(point.longitude - place.longitude) < 0.001)
        }
    }

    @Test func distancesAreRounded() {
        #expect(MapDistance.text(16_961) == "\(17_000.formatted()) km")
        #expect(MapDistance.text(1_234) == "\(1_200.formatted()) km")
        #expect(MapDistance.text(343) == "340 km")
    }

    @Test func theGridCoversTheMap() {
        #expect(WorldGrid.land.allSatisfy { $0.column < WorldGrid.columns && $0.row < WorldGrid.rows })
        // Paris is on land, the middle of the Atlantic is not.
        #expect(WorldGrid.land.contains { $0 == (60, 9) })
        #expect(!WorldGrid.land.contains { $0 == (46, 16) })
    }
}

struct TeachRingTests {
    @Test func stepsRunClockwiseFromTheTop() {
        let rect = CGRect(x: 0, y: 0, width: 312, height: 240)
        let points = (0..<4).map { RingGeometry.point(Double($0), of: 4, in: rect) }
        #expect(points.map { $0.x.rounded() } == [156, 264, 156, 48])
        #expect(points.map { $0.y.rounded() } == [24, 120, 216, 120])
    }
}

struct TeachBarTests {
    private func chart(_ kind: TeachChart.Kind, _ values: [Double], unit: String? = nil) -> TeachChart {
        TeachChart(kind: kind, title: "T", unit: unit, labels: values.indices.map(String.init), series: [.init(values: values)], basis: .example)
    }

    @Test func barsStartAtZeroAndTheLongestFillsTheWidth() {
        let bars = TeachBar.bars(for: chart(.bar, [50, 200, 0]))
        #expect(bars.map(\.start) == [0, 0, 0])
        #expect(bars.map(\.length) == [0.25, 1, 0])
    }

    @Test func sharesAreDrawnAgainstTheWhole() {
        #expect(TeachBar.bars(for: chart(.bar, [50, 25], unit: "%")).map(\.length) == [0.5, 0.25])
        #expect(TeachBar.bars(for: chart(.bar, [40, 10], unit: "of 50")).map(\.length) == [0.8, 0.2])
        // Growth can pass 100%.
        #expect(TeachBar.bars(for: chart(.bar, [100, 200], unit: "%")).map(\.length) == [0.5, 1])
        #expect(TeachBar.whole(of: chart(.bar, [1, 2], unit: "ms")) == nil)
    }

    @Test func partsFollowEachOtherAndFillTheWidth() {
        let bars = TeachBar.bars(for: chart(.parts, [1, 1, 2]))
        #expect(bars.map(\.start) == [0, 0.25, 0.5])
        #expect(bars.map(\.length) == [0.25, 0.25, 0.5])
    }

    @Test func valuesCarryTheirUnit() {
        #expect(chart(.bar, [1, 2]).text(for: 1.5) == 1.5.formatted())
        #expect(chart(.bar, [1, 2], unit: "%").text(for: 12) == "12%")
        #expect(chart(.bar, [1, 2], unit: "x").text(for: 4) == "4x")
        #expect(chart(.bar, [1, 2], unit: "$").text(for: 40) == "$40")
        #expect(chart(.bar, [1, 2], unit: "ms").text(for: 80) == "80 ms")
        #expect(chart(.bar, [1, 2]).text(for: 164_100_000_000) == "\(164.1.formatted()) billion")
        #expect(chart(.bar, [1, 2]).text(for: 1_000_000_000_000) == "1 trillion")
    }

    @Test func actorsStandInTheMiddleOfEqualColumns() {
        let rect = CGRect(x: 0, y: 0, width: 300, height: 10)
        #expect((0..<3).map { SequenceColumns.center($0, of: 3, in: rect) } == [50, 150, 250])
    }

    @Test func aLostMessageStopsBetweenTwoActors() {
        #expect((1...3).map { SequenceColumns.lostShare(span: $0) } == [0.5, 0.75, 0.5])
    }
}

struct DataTableLayoutTests {
    @Test func columnsKeepTheirFullWidthWhenTheyFit() {
        #expect(DataTableLayout.widths(full: [50, 100], words: [30, 40], available: 200) == [50, 100])
    }

    @Test func longColumnsGiveUpTheMost() {
        #expect(DataTableLayout.widths(full: [50, 250], words: [50, 50], available: 200) == [50, 150])
    }

    @Test func noColumnGetsLessThanItsLongestWord() {
        #expect(DataTableLayout.widths(full: [150, 250], words: [120, 100], available: 200) == [120, 100])
    }
}
