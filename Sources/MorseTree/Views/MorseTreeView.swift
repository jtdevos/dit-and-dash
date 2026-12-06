import SwiftUI

/// Huffman-style interactive binary tree visualization of ITU Morse Code.
/// Left branches = Dit (·), Right branches = Dah (—).
/// In Dark Mode, features luminous phosphor traces, a following ambient spotlight,
/// comet-tail edge sparks, and subtle celebration flourishes.
struct MorseTreeView: View {
    let engine: MorseEngine
    @Environment(\.colorScheme) private var colorScheme

    @State private var hoveredNodeID: String? = nil
    @State private var sparkProgress: Double = 1.0
    @State private var shakeOffset: CGFloat = 0.0
    @State private var celebrationProgress: Double = 1.0

    // Transient notification toast that fades away so the tree stays uncluttered
    @State private var toastMessage: String? = nil
    @State private var toastAccent: Color = MorseTheme.brassColor
    @State private var toastDismissTask: Task<Void, Never>? = nil

    var body: some View {
        GeometryReader { geo in
            let nodes = engine.treeNodes
            let maxDepth = engine.maxDepth
            let nodePositions = computePositions(nodes: nodes, maxDepth: maxDepth, size: geo.size)
            let activePath = engine.currentPath
            let previewSymbol: MorseSymbol? = engine.isManualKeyDown ? engine.liveManualSymbol : nil

            ZStack {
                // Crisp flat dot grid
                DotGridBackground()

                // Branch direction compass cues near the top
                directionGuides(width: geo.size.width)

                // Branches, phosphor glow, comet-tail spark, & celebration flourish
                Canvas { context, size in
                    drawEdges(
                        in: &context,
                        nodes: nodes,
                        positions: nodePositions,
                        activePath: activePath,
                        previewSymbol: previewSymbol
                    )
                    if celebrationProgress < 1.0 {
                        drawCelebrationFlourish(in: &context, size: size, progress: celebrationProgress)
                    }
                }
                .allowsHitTesting(false)

                // Interactive nodes
                ForEach(nodes) { node in
                    if let pos = nodePositions[node.id] {
                        let isCurrent = node.path == activePath
                        let isOnPath = MorseTreeData.isOnActivePath(node.path, current: activePath)
                        let isReachable = MorseTreeData.isReachable(node.path, from: activePath)
                        let isPreviewTarget = isPreviewNextNode(node: node, activePath: activePath, preview: previewSymbol)

                        MorseNodePill(
                            node: node,
                            isCurrent: isCurrent,
                            isOnPath: isOnPath,
                            isReachable: isReachable,
                            isPreviewTarget: isPreviewTarget,
                            isHovered: hoveredNodeID == node.id,
                            isSignalActive: engine.isSignalActive,
                            commitProgress: isCurrent ? engine.commitProgress : 0.0,
                            isCompact: maxDepth >= 5,
                            colorScheme: colorScheme
                        )
                        .position(pos)
                        .onHover { hovering in
                            hoveredNodeID = hovering ? node.id : (hoveredNodeID == node.id ? nil : hoveredNodeID)
                        }
                        .onTapGesture {
                            if !node.path.isEmpty {
                                engine.demonstrateNode(node)
                            }
                        }
                    }
                }

                // Transient notification toast at bottom-center (fades away automatically)
                if let message = toastMessage {
                    VStack {
                        Spacer()
                        HStack(spacing: 7) {
                            Circle()
                                .fill(toastAccent)
                                .frame(width: 7, height: 7)
                            Text(message)
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(MorseTheme.inkPrimary(colorScheme))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(MorseTheme.recessedBackground(colorScheme).opacity(0.94))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1))
                        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.07), radius: 5, y: 2)
                        .padding(.bottom, 10)
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .allowsHitTesting(false)
                }
            }
            .offset(x: shakeOffset)
        }
        .background(MorseTheme.surfaceBackground(colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    colorScheme == .dark
                        ? Color.white.opacity(0.12)
                        : MorseTheme.subtleBorder(colorScheme),
                    lineWidth: 1
                )
        )
        .shadow(
            color: colorScheme == .dark ? Color.black.opacity(0.45) : Color.black.opacity(0.04),
            radius: colorScheme == .dark ? 14 : 4,
            y: 4
        )
        .onAppear {
            let total = engine.treeNodes.filter { $0.character != nil }.count
            showToast(
                "\(total) characters ready  ·  Click any letter to hear & trace it",
                accent: MorseTheme.brass(colorScheme),
                duration: 3.4
            )
        }
        .onChange(of: engine.showDigits) { _, newValue in
            let total = engine.treeNodes.filter { $0.character != nil }.count
            showToast(
                newValue ? "\(total) characters ready (A–Z, 0–9)" : "\(total) characters ready (A–Z)",
                accent: MorseTheme.dah(colorScheme),
                duration: 2.2
            )
        }
        .onChange(of: engine.currentPath) { _, newPath in
            if newPath.isEmpty {
                scheduleToastDismiss(after: 1.0)
            } else {
                let remaining = engine.reachableCharacterCount
                let accent = newPath.last.map { MorseTheme.symbolColor($0, colorScheme) } ?? MorseTheme.brass(colorScheme)
                if let ch = engine.currentCharacter {
                    showToast("At \(ch)  ·  \(remaining) reachable", accent: accent, duration: 2.4)
                } else {
                    showToast("\(remaining) reachable", accent: accent, duration: 2.4)
                }
            }
        }
        .onChange(of: engine.lastStepID) { _, _ in
            sparkProgress = 0.0
            withAnimation(.easeOut(duration: 0.28)) {
                sparkProgress = 1.0
            }
        }
        .onChange(of: engine.offMapShakeCount) { _, _ in
            triggerGentleShake()
        }
        .onChange(of: engine.practiceCelebrationCount) { _, _ in
            celebrationProgress = 0.0
            withAnimation(.easeOut(duration: 0.95)) {
                celebrationProgress = 1.0
            }
            if let word = engine.practiceWord {
                showToast("Nice! You tapped \"\(word)\"", accent: MorseTheme.successColor, duration: 2.2)
            }
        }
    }

    private func showToast(_ message: String, accent: Color, duration: TimeInterval) {
        toastDismissTask?.cancel()
        toastAccent = accent
        withAnimation(.easeOut(duration: 0.18)) {
            toastMessage = message
        }
        scheduleToastDismiss(after: duration)
    }

    private func scheduleToastDismiss(after duration: TimeInterval) {
        toastDismissTask?.cancel()
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                toastMessage = nil
            }
        }
    }

    // MARK: - Direction Guides

    private func directionGuides(width: CGFloat) -> some View {
        let ditC = MorseTheme.dit(colorScheme)
        let dahC = MorseTheme.dah(colorScheme)

        return HStack {
            HStack(spacing: 5) {
                Image(systemName: "arrow.down.left")
                    .font(.system(size: 12, weight: .bold))
                Text("DIT (·)")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
            }
            .foregroundStyle(ditC)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(ditC.opacity(colorScheme == .dark ? 0.13 : 0.10))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(ditC.opacity(colorScheme == .dark ? 0.28 : 0.0), lineWidth: 1))

            Spacer()

            HStack(spacing: 5) {
                Text("DAH (—)")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                Image(systemName: "arrow.down.right")
                    .font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(dahC)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(dahC.opacity(colorScheme == .dark ? 0.13 : 0.10))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(dahC.opacity(colorScheme == .dark ? 0.28 : 0.0), lineWidth: 1))
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }

    // MARK: - Layout & Edge Drawing

    private func computePositions(nodes: [MorseNode], maxDepth: Int, size: CGSize) -> [String: CGPoint] {
        let padX: CGFloat = maxDepth >= 5 ? 24 : 36
        let topY: CGFloat = 36
        let bottomPad: CGFloat = 62
        let usableWidth = max(100, size.width - padX * 2)
        let usableHeight = max(100, size.height - topY - bottomPad)

        var map: [String: CGPoint] = [:]
        for node in nodes {
            let x = padX + CGFloat(node.normalizedX) * usableWidth
            let yFraction = maxDepth > 0 ? CGFloat(node.depth) / CGFloat(maxDepth) : 0
            let y = topY + yFraction * usableHeight
            map[node.id] = CGPoint(x: x, y: y)
        }
        return map
    }

    private func isPreviewNextNode(node: MorseNode, activePath: [MorseSymbol], preview: MorseSymbol?) -> Bool {
        guard let preview else { return false }
        return node.path == activePath + [preview]
    }

    private func drawEdges(
        in context: inout GraphicsContext,
        nodes: [MorseNode],
        positions: [String: CGPoint],
        activePath: [MorseSymbol],
        previewSymbol: MorseSymbol?
    ) {
        let isDark = colorScheme == .dark
        let inactiveColor = isDark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.10)
        let casingColor = MorseTheme.surfaceBackground(colorScheme)

        // Draw inactive/reachable routes first, then active/preview routes on top so active transit lines always read cleanly
        let orderedNodes = nodes.sorted { a, b in
            let aActive = MorseTreeData.isOnActivePath(a.path, current: activePath) ? 1 : 0
            let bActive = MorseTreeData.isOnActivePath(b.path, current: activePath) ? 1 : 0
            return aActive < bActive
        }

        for node in orderedNodes {
            guard let parentID = node.parentID,
                  let from = positions[parentID],
                  let to = positions[node.id],
                  let sym = node.lastSymbol else {
                continue
            }

            let isOnActivePath = MorseTreeData.isOnActivePath(node.path, current: activePath)
            let isReachable = MorseTreeData.isReachable(node.path, from: activePath)
            let isPreviewEdge = isPreviewNextNode(node: node, activePath: activePath, preview: previewSymbol)

            let edgePath = transitRoutePath(from: from, to: to)
            let symColor = MorseTheme.symbolColor(sym, colorScheme)

            if isOnActivePath {
                // Crisp transit-map outer casing + bold bus-route ribbon
                context.stroke(
                    edgePath,
                    with: .color(casingColor),
                    style: StrokeStyle(lineWidth: 10.5, lineCap: .round, lineJoin: .round)
                )
                context.stroke(
                    edgePath,
                    with: .color(symColor),
                    style: StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round)
                )
            } else if isPreviewEdge {
                context.stroke(
                    edgePath,
                    with: .color(symColor.opacity(0.9)),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round, dash: [8, 7])
                )
            } else if isReachable {
                let opacity = activePath.isEmpty ? (isDark ? 0.50 : 0.48) : (isDark ? 0.68 : 0.64)
                context.stroke(
                    edgePath,
                    with: .color(symColor.opacity(opacity)),
                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
                )
            } else {
                context.stroke(
                    edgePath,
                    with: .color(inactiveColor),
                    style: StrokeStyle(lineWidth: 3.0, lineCap: .round, lineJoin: .round)
                )
            }

            // Draw · / — route markers cleanly above the horizontal transit corridor
            if node.depth <= 2 || isOnActivePath || isPreviewEdge {
                let turnY = from.y + (to.y - from.y) * 0.48
                let midX = (from.x + to.x) * 0.5
                let badgeY = turnY - 14.5

                let badgeOpacity: Double = isOnActivePath || isPreviewEdge ? 1.0 : (isReachable ? 0.85 : 0.25)
                let badgeText = Text(sym.displayGlyph)
                    .font(.system(size: sym == .dit ? 19 : 13.5, weight: .black, design: .rounded))
                    .foregroundColor(isOnActivePath || isPreviewEdge ? symColor : MorseTheme.inkSecondary(colorScheme).opacity(badgeOpacity))
                context.draw(badgeText, at: CGPoint(x: midX, y: badgeY))
            }
        }

        // Traveling transit dot along the rounded bus-route path
        if sparkProgress < 1.0,
           let stepped = engine.lastSteppedEdge,
           let from = positions[stepped.from],
           let to = positions[stepped.to] {
            let sparkColor = MorseTheme.symbolColor(stepped.symbol, colorScheme)

            for step in 1...3 {
                let tailT = max(0.0, sparkProgress - Double(step) * 0.06)
                let tailPt = transitRoutePoint(t: tailT, from: from, to: to)
                let fade = 1.0 - (Double(step) / 4.0)
                let r = CGFloat(5.0 * fade)
                context.fill(
                    Path(ellipseIn: CGRect(x: tailPt.x - r, y: tailPt.y - r, width: r * 2, height: r * 2)),
                    with: .color(sparkColor.opacity(0.45 * fade))
                )
            }

            let pt = transitRoutePoint(t: sparkProgress, from: from, to: to)
            let ring = CGRect(x: pt.x - 7, y: pt.y - 7, width: 14, height: 14)
            let core = CGRect(x: pt.x - 3.8, y: pt.y - 3.8, width: 7.6, height: 7.6)
            context.fill(Path(ellipseIn: ring), with: .color(sparkColor.opacity(0.55)))
            context.fill(Path(ellipseIn: core), with: .color(.white))
        }
    }

    /// Rounded-corner orthogonal bus-route / transit-map path between parent and child station.
    private func transitRoutePath(from: CGPoint, to: CGPoint) -> Path {
        var path = Path()
        let turnY = from.y + (to.y - from.y) * 0.48
        let corner1 = CGPoint(x: from.x, y: turnY)
        let corner2 = CGPoint(x: to.x, y: turnY)

        let dx = abs(to.x - from.x)
        let dy1 = abs(turnY - from.y)
        let dy2 = abs(to.y - turnY)
        let radius = min(16.0, dx * 0.42, dy1 * 0.45, dy2 * 0.45)

        path.move(to: from)
        if radius > 1.0 {
            path.addArc(tangent1End: corner1, tangent2End: corner2, radius: radius)
            path.addArc(tangent1End: corner2, tangent2End: to, radius: radius)
            path.addLine(to: to)
        } else {
            path.addLine(to: corner1)
            path.addLine(to: corner2)
            path.addLine(to: to)
        }
        return path
    }

    /// Samples a point at normalized progress t in [0, 1] along the 3-segment transit route.
    private func transitRoutePoint(t: Double, from: CGPoint, to: CGPoint) -> CGPoint {
        let turnY = from.y + (to.y - from.y) * 0.48
        let seg1 = abs(turnY - from.y)
        let seg2 = abs(to.x - from.x)
        let seg3 = abs(to.y - turnY)
        let total = max(1.0, seg1 + seg2 + seg3)
        let dist = CGFloat(t) * total

        if dist <= seg1 {
            let f = seg1 > 0 ? dist / seg1 : 0
            return CGPoint(x: from.x, y: from.y + (turnY - from.y) * f)
        } else if dist <= seg1 + seg2 {
            let f = seg2 > 0 ? (dist - seg1) / seg2 : 0
            return CGPoint(x: from.x + (to.x - from.x) * f, y: turnY)
        } else {
            let f = seg3 > 0 ? (dist - seg1 - seg2) / seg3 : 0
            return CGPoint(x: to.x, y: turnY + (to.y - turnY) * f)
        }
    }

    /// Gentle celebratory ring of glowing sparks when a practice word is completed.
    private func drawCelebrationFlourish(in context: inout GraphicsContext, size: CGSize, progress: Double) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.38)
        let count = 14
        let fade = max(0.0, 1.0 - progress)
        let radius = CGFloat(30 + progress * 150)

        for i in 0..<count {
            let angle = (Double(i) / Double(count)) * 2.0 * .pi + progress * 0.35
            let x = center.x + cos(angle) * radius
            let y = center.y + sin(angle) * radius * 0.65
            let color: Color = i % 3 == 0
                ? MorseTheme.dit(colorScheme)
                : (i % 3 == 1 ? MorseTheme.dah(colorScheme) : MorseTheme.brass(colorScheme))
            let r = CGFloat(4.5 * fade + 1.2)
            let glowR = r * 2.6
            context.fill(
                Path(ellipseIn: CGRect(x: x - glowR, y: y - glowR, width: glowR * 2, height: glowR * 2)),
                with: .color(color.opacity(0.30 * fade))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                with: .color(color.opacity(0.9 * fade))
            )
        }
    }

    private func cubicPoint(t: Double, p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint) -> CGPoint {
        let u = 1.0 - t
        let tt = t * t
        let uu = u * u
        let uuu = uu * u
        let ttt = tt * t
        let x = uuu * p0.x + 3 * uu * t * p1.x + 3 * u * tt * p2.x + ttt * p3.x
        let y = uuu * p0.y + 3 * uu * t * p1.y + 3 * u * tt * p2.y + ttt * p3.y
        return CGPoint(x: x, y: y)
    }

    private func triggerGentleShake() {
        withAnimation(.easeInOut(duration: 0.06)) { shakeOffset = -7 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            withAnimation(.easeInOut(duration: 0.06)) { shakeOffset = 7 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.easeInOut(duration: 0.06)) { shakeOffset = -4 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { shakeOffset = 0 }
        }
    }
}

/// An individual circular node on the Morse binary tree.
private struct MorseNodePill: View {
    let node: MorseNode
    let isCurrent: Bool
    let isOnPath: Bool
    let isReachable: Bool
    let isPreviewTarget: Bool
    let isHovered: Bool
    let isSignalActive: Bool
    let commitProgress: Double
    let isCompact: Bool
    let colorScheme: ColorScheme

    private var isDark: Bool { colorScheme == .dark }

    private var diameter: CGFloat {
        if node.depth == 0 { return 42 }
        if isCompact {
            return node.depth >= 5 ? 29 : (node.depth == 4 ? 34 : 39)
        } else {
            return node.depth >= 4 ? 42 : (node.depth == 3 ? 44 : 46)
        }
    }

    private var accentColor: Color {
        if let last = node.lastSymbol {
            return MorseTheme.symbolColor(last, colorScheme)
        }
        return MorseTheme.brass(colorScheme)
    }

    var body: some View {
        ZStack {
            // Subtle flat ring on current or preview node (no gradients)
            if isCurrent || isPreviewTarget {
                Circle()
                    .fill(accentColor.opacity(isCurrent ? (isDark ? 0.18 : 0.16) : 0.12))
                    .frame(width: diameter + 14, height: diameter + 14)
            }

            // Main transit-station disc with bold colored station ring
            Circle()
                .fill(fillColor)
                .frame(width: diameter, height: diameter)
                .overlay(
                    Circle()
                        .stroke(borderColor, lineWidth: isCurrent ? 3.2 : (isOnPath || isHovered || isPreviewTarget ? 2.8 : 2.2))
                )
                .shadow(
                    color: isCurrent
                        ? accentColor.opacity(isDark ? 0.28 : 0.22)
                        : Color.black.opacity(isReachable ? 0.10 : 0.0),
                    radius: isCurrent ? 5 : 2,
                    y: 1
                )

            // Commit countdown ring on current node
            if isCurrent && commitProgress > 0.01 {
                Circle()
                    .trim(from: 0, to: commitProgress)
                    .stroke(
                        isDark ? Color.white.opacity(0.82) : accentColor,
                        style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: diameter + 7, height: diameter + 7)
            }

            // Node label
            if node.depth == 0 {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(isCurrent ? (isDark ? Color.black.opacity(0.88) : .white) : MorseTheme.brass(colorScheme))
            } else if let ch = node.character {
                Text(String(ch))
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(textColor)
            } else {
                Circle()
                    .fill(MorseTheme.inkSecondary(colorScheme).opacity(0.5))
                    .frame(width: 5, height: 5)
            }
        }
        .opacity(nodeOpacity)
        .scaleEffect(isCurrent ? 1.16 : (isHovered ? 1.09 : (isReachable ? 1.0 : 0.88)))
        .animation(.spring(response: 0.26, dampingFraction: 0.72), value: isCurrent)
        .animation(.easeOut(duration: 0.2), value: isReachable)
        .animation(.easeOut(duration: 0.14), value: isHovered)
        .contentShape(Circle())
        .help(tooltipText)
    }

    private var fontSize: CGFloat {
        if isCompact {
            return node.depth >= 5 ? 13.5 : (node.depth == 4 ? 15.5 : 17.5)
        }
        return node.depth >= 4 ? 18 : 20
    }

    private var fillColor: Color {
        if isCurrent {
            return accentColor
        }
        if isOnPath {
            return accentColor.opacity(isDark ? 0.30 : 0.16)
        }
        if isPreviewTarget {
            return accentColor.opacity(isDark ? 0.24 : 0.12)
        }
        return MorseTheme.surfaceBackground(colorScheme)
    }

    private var borderColor: Color {
        if isCurrent || isOnPath || isPreviewTarget {
            return accentColor
        }
        if isHovered {
            return accentColor.opacity(0.9)
        }
        if isDark && isReachable {
            return accentColor.opacity(0.36)
        }
        return MorseTheme.inkPrimary(colorScheme).opacity(isReachable ? 0.22 : 0.12)
    }

    private var textColor: Color {
        if isCurrent {
            return isDark ? Color(red: 0.05, green: 0.06, blue: 0.08) : .white
        }
        return MorseTheme.inkPrimary(colorScheme)
    }

    private var nodeOpacity: Double {
        if isCurrent || isOnPath || isPreviewTarget { return 1.0 }
        if isReachable { return 1.0 }
        return isDark ? 0.17 : 0.18
    }

    private var tooltipText: String {
        if node.depth == 0 {
            return "Root — start tapping dots (·) or dashes (—)"
        }
        if let ch = node.character {
            return "\(ch)  (\(node.codeString)) — click to play"
        }
        return "\(node.codeString) — intermediate branch"
    }
}
