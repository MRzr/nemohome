import SwiftUI

extension View {
    /// The tab's header: its name under Nemo in the same living scene as on Dnes. It slides up with the
    /// page until only a low strip with the name is left. `isTyping` leaves just the strip right away.
    func sceneHeader(_ title: String, isTyping: Bool = false) -> some View {
        modifier(SceneHeader(title: title, isTyping: isTyping, accessory: EmptyView(), hasAccessory: false))
    }

    /// With the page switch ("Členové | Místnosti") under it, which stays visible.
    func sceneHeader<Accessory: View>(_ title: String, @ViewBuilder accessory: () -> Accessory) -> some View {
        modifier(SceneHeader(title: title, isTyping: false, accessory: accessory(), hasAccessory: true))
    }

    /// On every scrolling page under a `sceneHeader`: the header follows how far it is scrolled.
    func drivesSceneHeader() -> some View { modifier(HeaderDriver()) }
}

/// How far the header is slid up. Kept apart from the pages, so scrolling redraws only the header.
@MainActor
@Observable
final class HeaderState {
    /// By scrolling page (two side by side in landscape): the header follows the one scrolled furthest.
    fileprivate var offsets: [UUID: CGFloat] = [:]
    fileprivate var typing = false
    /// Height of the header under the navigation bar, and where that starts on the screen.
    fileprivate var height: CGFloat = 122
    fileprivate var top: CGFloat = 0

    /// Only a few points stay under the navigation bar.
    fileprivate var longest: CGFloat { max(0, height - 6) }
    fileprivate var shrink: CGFloat { typing ? longest : min(longest, max(0, offsets.values.max() ?? 0)) }
    /// 0 = whole header, 1 = strip.
    fileprivate var progress: Double { longest > 0 ? shrink / longest : 0 }
}

private struct HeaderDriver: ViewModifier {
    @Environment(HeaderState.self) private var header: HeaderState?
    @State private var id = UUID()
    @State private var last: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
                last = offset
                header?.offsets[id] = offset
            }
            .onAppear { header?.offsets[id] = last }
            .onDisappear { header?.offsets[id] = nil }
    }
}

private struct SceneHeader<Accessory: View>: ViewModifier {
    let title: String
    let isTyping: Bool
    let accessory: Accessory
    let hasAccessory: Bool
    @State private var header = HeaderState()

    func body(content: Content) -> some View {
        let look = Look.shared
        content
            .environment(header)
            .safeAreaInset(edge: .top, spacing: 0) {
                VStack(spacing: 0) {
                    HeaderScene(title: title, header: header).zIndex(1)
                    if hasAccessory {
                        accessory
                            .padding(.horizontal)
                            .padding(.top, 10)
                            .padding(.bottom, 8)
                            .background { AccessoryPlate(header: header) }
                    } else {
                        Color.clear.frame(height: 10)
                    }
                }
                .modifier(SlidesUp(header: header))
            }
            .onChange(of: isTyping) { _, typing in
                withAnimation(.snappy) { header.typing = typing }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { StripTitle(title: title, header: header) }
            }
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbarColorScheme(look.sceneNeedsDarkText ? .light : .dark, for: .navigationBar)
    }
}

/// Moves the header up with the page. The room it takes stays the same while scrolling, so the page
/// doesn't jump; only while typing does it really get smaller.
private struct SlidesUp: ViewModifier {
    let header: HeaderState

    func body(content: Content) -> some View {
        content
            .offset(y: -header.shrink)
            .padding(.bottom, header.typing ? -header.longest : 0)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { header.top = $0 }
    }
}

/// The name in the navigation bar once the big one has slid under it.
private struct StripTitle: View {
    let title: String
    let header: HeaderState

    var body: some View {
        let shown = header.progress > 0.75
        Text(title)
            .font(.serif(23))
            .lineLimit(1)
            .foregroundStyle(Look.shared.sceneText)
            .opacity(shown ? 1 : 0)
            .animation(.easeOut(duration: 0.15), value: shown)
            .accessibilityHidden(!shown)
    }
}

/// Behind the page switch, so that cards don't show through around it when they slide under.
private struct AccessoryPlate: View {
    let header: HeaderState

    var body: some View {
        LinearGradient(stops: [.init(color: Theme.backgroundTop, location: 0),
                               .init(color: Theme.backgroundTop, location: 0.86),
                               .init(color: Theme.backgroundTop.opacity(0), location: 1)],
                       startPoint: .top, endPoint: .bottom)
            .padding(.top, -40)
            .opacity(min(1, header.progress * 4))
    }
}

private struct HeaderScene: View {
    let title: String
    let header: HeaderState
    @Environment(\.verticalSizeClass) private var verticalSize
    @State private var nemo = NemoTaps()

    var body: some View {
        let look = Look.shared
        let low = verticalSize == .compact
        let shade = Color(hex: "#141A3C")
        let progress = header.progress
        Text(title)
            .font(.serif(low ? 30 : 42, relativeTo: .largeTitle))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .foregroundStyle(.white)
            .shadow(color: shade.opacity(0.6), radius: 5, y: 1)
            .opacity(1 - min(1, progress * 1.6))
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 20)
            .padding(.bottom, low ? 2 : 8)
            .frame(maxWidth: .infinity, minHeight: low ? 46 : 122, alignment: .bottomLeading)
            .contentShape(Rectangle())
            .onTapGesture { nemo.tap() }
            .sensoryFeedback(.impact(flexibility: .soft), trigger: nemo.pokes)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { header.height = $0 }
            .background(alignment: .bottom) {
                let shape = UnevenRoundedRectangle(bottomLeadingRadius: low ? 20 : 34,
                                                   bottomTrailingRadius: low ? 20 : 34, style: .continuous)
                // As high as the header and everything above it, whatever is slid away: the scene never changes size.
                SceneView(environment: look.environment, time: look.time, pokes: nemo.pokes, isSick: nemo.isSick,
                          framing: .header(look.environment, low: low))
                    .overlay {
                        // The ground gets darker under the title, so the white name is readable everywhere.
                        LinearGradient(stops: [.init(color: shade.opacity(0), location: 0.5),
                                               .init(color: shade.opacity(0.64), location: 0.76),
                                               .init(color: shade.opacity(0.72), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .opacity(look.sceneNeedsDarkText ? 1 - progress : 1)
                    }
                    // The strip: a veil in the colour that the buttons and the clock can be read on.
                    .overlay { (look.sceneNeedsDarkText ? Color.white : shade).opacity(0.62 * progress) }
                    .frame(height: header.height + header.top)
                    .clipShape(shape)
                    .shadow(color: .black.opacity(0.16), radius: 9, y: 5)
                    // On its side it goes behind the camera too. Upright the closed Duo has its buttons
                    // in a rail at the side, and the scene must end before it.
                    .ignoresSafeArea(edges: low ? .horizontal : [])
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}
