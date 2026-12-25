// Run with: xcrun swiftc ios/Shared/WidgetSession.swift ios/QA/WidgetSnapshotOrderingCheck.swift -o /tmp/carcar-widget-order && /tmp/carcar-widget-order
import Foundation

@main
struct WidgetSnapshotOrderingCheck {
    static func main() {
        func stamp(_ text: String) -> Int64? {
            WidgetSnapshots.timestampMicros(text)
        }
        let older = stamp("2026-12-07T10:00:00.123001Z")
        let newer = stamp("2026-12-07T19:00:00.123002+09:00")
        precondition(newer != nil && older != nil && newer! - older! == 1)
        precondition(stamp("2026-12-07T10:00:00.120000Z") == stamp("2026-12-07T10:00:00.12Z"))
        precondition(stamp("2026-12-07T10:00:00Z") == stamp("2026-12-07T10:00:00.000000Z"))
        precondition(stamp("1969-12-31T23:59:59.999999Z") == -1)
        precondition(stamp("2026-12-07T10:00:00.123001789Z") == older)
        precondition(stamp("invalid") == nil)
        print("Widget timestamp ordering preserves microseconds, offsets and whole seconds.")
    }
}
