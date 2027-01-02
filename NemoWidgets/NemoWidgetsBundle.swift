import SwiftUI
import WidgetKit

@main
struct NemoWidgetsBundle: WidgetBundle {
    var body: some Widget {
        AgendaWidget()
        ShoppingWidget()
        ShopWidget()
        TogetherWidget()
    }
}
