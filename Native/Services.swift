import ActivityKit
import DeviceActivity
import FamilyControls
import ManagedSettings
import SwiftUI
import UIKit

@MainActor
private struct Selection: View {
    @Environment(\.dismiss) var dismiss
    @State var choice: FamilyActivitySelection
    let change: (FamilyActivitySelection) -> Void

    var body: some View {
        NavigationStack {
            FamilyActivityPicker(selection: $choice)
                .navigationTitle("选择要暂停的 App")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) {
                        Button("取消") { dismiss() }
                    }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("保存") { change(choice); dismiss() }
                    }
                }
        }
    }
}

@objc(FlightServices)
@MainActor
final class FlightServices: NSObject {
    private static let defaults = UserDefaults.standard
    private static var subs = Bundle.main.builtInPlugInsURL
    private static var name = DeviceActivityName("CloudFlight")
    private static var choice: FamilyActivitySelection {
        guard let data = defaults.data(forKey:"shieldList"),
              let decoded = try? JSONDecoder().decode(FamilyActivitySelection.self,from:data)
        else { return FamilyActivitySelection() }
        return decoded
    }
    private static func installed(_ plugin: String) -> Bool {
        guard let path = subs?.appendingPathComponent(plugin+".appex").path else {return false}
        return FileManager.default.fileExists(atPath:path)
    }

    @objc(configure:completion:)
    static func configure(_ parent:UIViewController, completion:@escaping (String)->Void) {
        guard installed("CloudShield") else {completion("签名包未保留应用锁扩展。"); return}
        Task {
            do {
                try await AuthorizationCenter.shared.requestAuthorization(for:.individual)
                let picker = Selection(choice: choice) { selection in
                    let count = selection.applicationTokens.count
                    defaults.set(try? JSONEncoder().encode(selection), forKey:"shieldList")
                    defaults.set(count > 0,forKey:"lockOn")
                    completion(count > 0 ? "飞行中将暂停 \(count) 个 App，暂停航程即可解除。" : "应用锁已关闭。请逐个选择 App，整类选择不会生效。")
                }
                parent.present(UIHostingController(rootView:picker),animated:true)
            } catch {
                defaults.set(false,forKey:"lockOn")
                completion("未获得屏幕使用时间授权。请检查个人授权和家庭控制签名权限。")
            }
        }
    }
    private static func protect(_ phase: Int, end:Date) {
        guard defaults.bool(forKey:"lockOn") || defaults.bool(forKey:"lockActive") else {return}
        guard installed("CloudShield"), AuthorizationCenter.shared.authorizationStatus == .approved else {
            defaults.set(false,forKey:"lockOn")
            defaults.set("应用锁未授权，请检查签名和系统权限。",forKey:"lockInfo")
            return
        }
        let settings=ManagedSettingsStore(named:.init("CloudFlight"))
        let center=DeviceActivityCenter()
        settings.clearAllSettings()
        center.stopMonitoring([name])
        defaults.set(false,forKey:"lockActive")
        guard phase == 1, defaults.bool(forKey:"lockOn"), end > Date(), !choice.applicationTokens.isEmpty else { return }
        let calendar=Calendar.current
        let fields:Set<Calendar.Component>=[.year,.month,.day,.hour,.minute,.second]
        // Supply at least the system's 15-minute interval. The shield itself starts now.
        let start=min(Date().addingTimeInterval(-1),end.addingTimeInterval(-960))
        let schedule=DeviceActivitySchedule(intervalStart:calendar.dateComponents(fields,from:start),
                                            intervalEnd:calendar.dateComponents(fields,from:end), repeats:false)
        do {
            try center.startMonitoring(name,during:schedule)
            settings.shield.applications=choice.applicationTokens
            defaults.set(true,forKey:"lockActive")
            defaults.set("应用锁已开启，暂停或结束航程可解除。",forKey:"lockInfo")
        } catch {
            settings.clearAllSettings()
            defaults.set("本次系统定时未获批准，未锁定应用。",forKey:"lockInfo")
        }
    }
    @objc(sync:)
    static func sync(_ flight: NSDictionary) {
        let phase=flight["phase"] as? Int ?? 0
        let end=Date(timeIntervalSince1970: flight["end"] as? Double ?? 0)
        protect(phase,end:end)
        guard #available(iOS 16.2,*),installed("CloudIsland") else { return }
        let visible=defaults.bool(forKey:"island") && (phase == 1 || phase == 2)
        let number=flight["number"] as? String ?? "CF"
        let list=Activity<RouteState>.activities
        for item in list where !visible || item.attributes.number != number {
            Task { await item.end(nil,dismissalPolicy:.immediate) }
        }
        guard visible,ActivityAuthorizationInfo().areActivitiesEnabled else {return}
        let seconds=flight["remaining"] as? Double ?? 0
        let progress=flight["progress"] as? Double ?? 0
        let duration=seconds/max(0.00001,1-progress)
        let value=RouteState.ContentState(start:end.addingTimeInterval(-duration),end:end,hold:phase==2,
                                          remaining:Int(ceil(seconds)),progress:progress,seat:flight["seat"] as? String ?? "")
        let content=ActivityContent(state:value,staleDate:phase == 1 ? end : nil)
        if let item=list.first(where:{$0.attributes.number == number}) {
            Task {await item.update(content)}
        } else if phase==1 && UIApplication.shared.applicationState == .active {
            let route=RouteState(origin:flight["a"] as? String ?? "",destination:flight["b"] as? String ?? "",number:number)
            do {
                _ = try Activity.request(attributes:route,content:content,pushType:nil)
                defaults.removeObject(forKey:"liveError")
            } catch { defaults.set("实时活动未启动，请检查系统设置和签名包是否保留小组件。",forKey:"liveError") }
        }
    }
}
