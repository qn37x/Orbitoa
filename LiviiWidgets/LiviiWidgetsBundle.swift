import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(WidgetKit)
/// WidgetKit extension entry point exposing Livii's Today widgets and Focus Live Activity.
@main
struct LiviiWidgetsBundle: WidgetBundle {
    var body: some Widget {
        LiviiTodayWidget()
        #if canImport(ActivityKit)
        LiviiFocusLiveActivity()
        #endif
    }
}
#endif
