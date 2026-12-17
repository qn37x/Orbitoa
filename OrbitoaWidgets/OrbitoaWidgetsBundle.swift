import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(WidgetKit)
/// WidgetKit extension entry point exposing Orbitoa's Today widgets and Focus Live Activity.
@main
struct OrbitoaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        OrbitoaTodayWidget()
        #if canImport(ActivityKit)
        OrbitoaFocusLiveActivity()
        #endif
    }
}
#endif
