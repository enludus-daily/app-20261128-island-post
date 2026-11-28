import SwiftUI

/// 遊び方（3 ページ）：朝の郵便を日暮れまでに → 指でなぞる（速達・小包・道具）→ 仲良くなると橋がかかる
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let page = model.onboardingPage
        ZStack {
            LinearGradient(colors: [Theme.seaLight, Theme.sea], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: Theme.gapL) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(i == page ? Color.white : Color.white.opacity(0.4)).frame(width: i == page ? 26 : 8, height: 8)
                    }
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
                .padding(.top, Theme.gapM)
                OnboardingPicture(page: page)
                    .frame(maxWidth: 520)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).strokeBorder(.white.opacity(0.8), lineWidth: 3))
                    .padding(.horizontal, Theme.gapL)
                VStack(spacing: Theme.gapS) {
                    Text(title(page)).font(Theme.title(26)).foregroundStyle(.white).multilineTextAlignment(.center)
                        .shadow(color: Theme.seaFar.opacity(0.35), radius: 0, x: 0, y: 2)
                    Text(detail(page)).font(Theme.body(15)).foregroundStyle(.white.opacity(0.95)).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Theme.gapL)
                .id(page)
                .transition(.opacity.combined(with: .offset(y: 8)))
            }
            .frame(maxHeight: .infinity, alignment: .center)
            .safeAreaInset(edge: .bottom) {
                Group {
                    if page < 2 {
                        Button(tr("つぎへ", "Next")) {
                            withAnimation(.easeOut(duration: 0.25)) { model.onboardingPage += 1 }
                            model.pressTick += 1
                        }
                        .buttonStyle(ToyButtonStyle(height: 56))
                        .accessibilityIdentifier("main.onboardNext")
                    } else {
                        Button(tr("島へ行く", "To the island")) {
                            withAnimation(.easeOut(duration: 0.35)) { model.onboarded = true }
                            model.pressTick += 1
                        }
                        .buttonStyle(ToyButtonStyle(height: 56))
                        .accessibilityIdentifier("main.onboardStart")
                    }
                }
                .padding(.horizontal, Theme.gapL).padding(.bottom, Theme.gapM)
            }
        }
    }

    func title(_ p: Int) -> String {
        [tr("朝の郵便を、日暮れまでに", "Deliver before sunset"),
         tr("指でなぞって道順を引く", "Trace your route"),
         tr("届けるほど、島が広がる", "Friends build bridges")][p]
    }

    func detail(_ p: Int) -> String {
        [tr("ルリ島の郵便屋さんになって、手紙と小包を配ろう。毎日ちがう郵便が届く。", "You're the postie of Ruri Island. New letters and parcels arrive every morning."),
         tr("速達は 12:00 まで。小包は船着き場で受け取り、持つと重い。坂は徒歩・平地は自転車・浅瀬は小舟。", "Express by 12:00. Parcels wait at the pier and slow you down. Walk hills, bike the flats, boat the shallows."),
         tr("住人と仲良くなると、おみやげと橋。となりの小島へ行けるようになる。記録はこの端末の中だけ。", "Friendship brings gifts and bridges to new islets. Your records stay on this device.")][p]
    }
}

/// 遊び方の絵（本物の島の絵を使う。2 ページ目は道順をたどる動く見本）
struct OnboardingPicture: View {
    @Environment(AppModel.self) private var model
    let page: Int

    static let sampleRoute: [Cell] = {
        let p = Puzzle(seed: 0, mail: [], blocked: [], openIslets: [], limit: 0, best: 0, bestTool: .walk)
        let a = RouteDraft.shortest(from: World.office, to: World.house(of: 1), puzzle: p, tool: .walk) ?? [World.office]
        let b = RouteDraft.shortest(from: World.house(of: 1), to: World.house(of: 2), puzzle: p, tool: .walk) ?? []
        let c = RouteDraft.shortest(from: World.house(of: 2), to: World.house(of: 4), puzzle: p, tool: .walk) ?? []
        return a + b.dropFirst() + c.dropFirst()
    }()

    var body: some View {
        let open: Set<Int> = page == 2 ? [1] : []
        let vp = Viewport.around(open: open, teaser: page == 2 ? 2 : nil)
        let marks: [Int: MailKind] = page == 0 ? [0: .letter, 2: .express, 5: .parcel, 7: .letter] : [1: .letter, 2: .express, 4: .letter]
        GeometryReader { geo in
            let s = vp.tile(in: geo.size)
            ZStack {
                IslandBase(viewport: vp, open: open, blocked: [], marks: marks, showPier: page != 2).equatable()
                if page == 1 {
                    if model.still || Launch.isFreshUITest || model.reduceMotion {
                        RouteLayer(viewport: vp, route: Self.sampleRoute, walked: 6, bubbles: [])
                        PostmanFigure(tool: .walk, outfit: model.outfitColor, size: s * 1.1)
                            .position(vp.center(Self.sampleRoute[6], in: geo.size)).offset(y: -s * 0.25)
                    } else {
                        // 1 秒 8 こまで道をのばす（表示中だけ動く）
                        TimelineView(.periodic(from: .now, by: 0.125)) { tl in
                            let n = Self.sampleRoute.count
                            let k = Int(tl.date.timeIntervalSinceReferenceDate * 8) % (n + 10)
                            let shown = min(n, max(1, k))
                            RouteLayer(viewport: vp, route: Array(Self.sampleRoute.prefix(shown)), walked: 0, bubbles: [])
                            PostmanFigure(tool: .walk, outfit: model.outfitColor, size: s * 1.1)
                                .position(vp.center(Self.sampleRoute[shown - 1], in: geo.size)).offset(y: -s * 0.25)
                        }
                    }
                }
                if page == 2 {
                    Text(tr("♥ がたまると橋がかかる", "♥ builds bridges")).font(Theme.head(14)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10).padding(.vertical, 5).glass(Theme.radiusS)
                        .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 8)
                }
            }
        }
        .aspectRatio(CGFloat(vp.cols) / CGFloat(vp.rows), contentMode: .fit)
        .accessibilityHidden(true)
    }
}
