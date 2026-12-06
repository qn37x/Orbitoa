import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(WidgetKit)
/// WidgetKit extension entry point exposing Tiimo's Today widgets and Focus Live Activity.
@main
struct TiimoWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TiimoTodayWidget()
        #if canImport(ActivityKit)
        TiimoFocusLiveActivity()
        #endif
    }
}
#endif
