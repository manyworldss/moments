import SwiftUI

/// Every screen a tab can push.
enum Route: Hashable {
    case moment(String)
    case guess
    case saveOne
    /// Today's film, sport or music, with Another to keep browsing.
    case kind(Kind)
}

extension View {
    /// Registers every Route on a tab's stack. With a namespace, screens grow
    /// out of the card that opened them (zoom transition).
    func routes(_ path: Binding<[Route]>, zoom: Namespace.ID? = nil) -> some View {
        modifier(RouteDestinations(path: path, zoom: zoom))
    }

    @ViewBuilder
    func zoomed(from id: String, in zoom: Namespace.ID?) -> some View {
        if let zoom {
            navigationTransition(.zoom(sourceID: id, in: zoom))
        } else {
            self
        }
    }

    @ViewBuilder
    func zoomSource(_ id: String, in zoom: Namespace.ID?) -> some View {
        if let zoom {
            matchedTransitionSource(id: id, in: zoom)
        } else {
            self
        }
    }
}

private struct RouteDestinations: ViewModifier {
    @Binding var path: [Route]
    let zoom: Namespace.ID?
    @Environment(ContentStore.self) private var store

    func body(content: Content) -> some View {
        content.navigationDestination(for: Route.self) { route in
            switch route {
            case .moment(let id):
                if let m = store.byId[id] {
                    MomentView(moment: m).zoomed(from: id, in: zoom)
                }
            case .guess:
                GuessView { m in path.append(.moment(m.id)) }
                    .zoomed(from: "guess", in: zoom)
            case .saveOne:
                SaveOneView().zoomed(from: "saveone", in: zoom)
            case .kind(let kind):
                KindBrowser(kind: kind).zoomed(from: "door-\(kind.rawValue)", in: zoom)
            }
        }
    }
}

/// Today's film (or sport, or music), and Another to step to the next one.
struct KindBrowser: View {
    let kind: Kind
    @Environment(ContentStore.self) private var store
    @State private var offset = 0

    var body: some View {
        if let m = store.dayPick(store.list(kind), offset: offset) {
            MomentView(moment: m, eyebrow: "Today’s \(kind.label.lowercased())") {
                withAnimation(.smooth) { offset += 1 }
            }
            .id(m.id)
            .transition(.opacity)
        }
    }
}
