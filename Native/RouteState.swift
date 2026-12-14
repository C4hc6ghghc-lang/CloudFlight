import Foundation
import ActivityKit

@available(iOS 16.2, *)
struct RouteState: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
        var hold: Bool
        var remaining: Int
        var progress: Double
        var seat: String
    }
    var origin: String
    var destination: String
    var number: String
}
