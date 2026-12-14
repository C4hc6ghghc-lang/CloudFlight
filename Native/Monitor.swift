import DeviceActivity
import ManagedSettings

final class Monitor: DeviceActivityMonitor {
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        if activity.rawValue == "CloudFlight" {
            ManagedSettingsStore(named: .init("CloudFlight")).clearAllSettings()
        }
    }
}
