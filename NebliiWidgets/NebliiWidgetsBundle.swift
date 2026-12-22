import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(WidgetKit)
/// WidgetKit extension entry point exposing Neblii's Today widgets and Focus Live Activity.
@main
struct NebliiWidgetsBundle: WidgetBundle {
    var body: some Widget {
        NebliiTodayWidget()
        #if canImport(ActivityKit)
        NebliiFocusLiveActivity()
        #endif
    }
}
#endif
