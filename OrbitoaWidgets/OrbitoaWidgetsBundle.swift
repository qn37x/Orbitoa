import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(WidgetKit)
/// WidgetKit extension entry point exposing Yolloa's Today widgets and Focus Live Activity.
@main
struct YolloaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        YolloaTodayWidget()
        #if canImport(ActivityKit)
        YolloaFocusLiveActivity()
        #endif
    }
}
#endif
