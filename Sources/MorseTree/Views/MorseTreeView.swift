import SwiftUI

/// Huffman-style interactive binary tree visualization of ITU Morse Code.
/// Left branches = Dit (·), Right branches = Dah (—).
/// As the user taps dots and dashes, eliminated subtrees softly recede while
/// the active path glows and remaining reachable letters stay crisp and inviting.
struct MorseTreeView: View {
    let engine: MorseEngine
    @Environment(\.colorScheme) private var colorScheme

    @State private var hoveredNodeID: String? = nil
    @State private var sparkProgress: Double = 1.0
    @State private var shakeOffset: CGFloat = 0.0

    var body: some View {
        GeometryReader { geo in
            let nodes = engine.treeNodes
            let maxDepth = engine.maxDepth
            let nodePositions = computePositions(nodes: nodes, maxDepth: maxDepth, size: geo.size)
            let activePath = engine.currentPath
            let previewSymbol: MorseSymbol? = engine.isManualKeyDown ? engine.liveManualSymbol : nil

            ZStack {
                // Subtle drafting dot grid
                DotGridBackground()

                // Branch direction compass cues near the top
                directionGuides(width: geo.size.width)

                // Branches & animated edge spark
                Canvas { context, _ in
                    drawEdges(
                        in: &context,
                        nodes: nodes,
                        positions: nodePositions,
                        activePath: activePath,
                        previewSymbol: previewSymbol
                    )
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

                // Bottom-left subtle legend & reachable count pill
                VStack {
                    Spacer()
                    HStack {
                        narrowingStatusPill
                        Spacer()
                        Text("Click any letter to hear & trace it")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(MorseTheme.inkSecondary(colorScheme).opacity(0.75))
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                }
            }
            .offset(x: shakeOffset)
        }
        .background(MorseTheme.surfaceBackground(colorScheme))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(MorseTheme.subtleBorder(colorScheme), lineWidth: 1)
        )
        .onChange(of: engine.lastStepID) { _, _ in
            sparkProgress = 0.0
            withAnimation(.easeOut(duration: 0.24)) {
                sparkProgress = 1.0
            }
        }
        .onChange(of: engine.offMapShakeCount) { _, _ in
            triggerGentleShake()
        }
    }

    // MARK: - Direction Guides

    private func directionGuides(width: CGFloat) -> some View {
        HStack {
            HStack(spacing: 5) {
                Image(systemName: "arrow.down.left")
                    .font(.system(size: 10, weight: .bold))
                Text("DIT (·)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
            }
            .foregroundStyle(MorseTheme.ditColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(MorseTheme.ditColor.opacity(colorScheme == .dark ? 0.16 : 0.10))
            .clipShape(Capsule())

            Spacer()

            HStack(spacing: 5) {
                Text("DAH (—)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                Image(systemName: "arrow.down.right")
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(MorseTheme.dahColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(MorseTheme.dahColor.opacity(colorScheme == .dark ? 0.16 : 0.10))
            .clipShape(Capsule())
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }

    private var narrowingStatusPill: some View {
        let remaining = engine.reachableCharacterCount
        let total = engine.treeNodes.filter { $0.character != nil }.count
        return HStack(spacing: 6) {
            Circle()
                .fill(engine.currentPath.isEmpty ? MorseTheme.brassColor : MorseTheme.successColor)
                .frame(width: 7, height: 7)
            if engine.currentPath.isEmpty {
                Text("\(total) characters ready")
            } else if let ch = engine.currentCharacter {
                Text("At \(String(ch))  ·  \(remaining) reachable")
            } else {
                Text("\(remaining) reachable")
            }
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded))
        .foregroundStyle(MorseTheme.inkSecondary(colorScheme))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(MorseTheme.recessedBackground(colorScheme).opacity(0.85))
        .clipShape(Capsule())
        .animation(.easeInOut(duration: 0.2), value: remaining)
    }

    // MARK: - Layout & Edge Drawing

    private func computePositions(nodes: [MorseNode], maxDepth: Int, size: CGSize) -> [String: CGPoint] {
        let padX: CGFloat = maxDepth >= 5 ? 24 : 34
        let topY: CGFloat = 34
        let bottomPad: CGFloat = 46
        let usableWidth = max(100, size.width - padX * 2)
        let usableHeight = max(100, size.height - topY - bottomPad)

        var map: [String: CGPoint] = [:]
        for node in nodes {
            let x = padX + CGFloat(node.normalizedX) * usableWidth
            let yFraction = maxDepth > 0 ? CGFloat(node.depth) / CGFloat(maxDepth) : 0
            // Slight ease on vertical spacing so top levels feel airy and bottom leaves have breathing room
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
        let inactiveColor = colorScheme == .dark
            ? Color.white.opacity(0.11)
            : Color.black.opacity(0.10)

        for node in nodes {
            guard let parentID = node.parentID,
                  let from = positions[parentID],
                  let to = positions[node.id],
                  let sym = node.lastSymbol else {
                continue
            }

            let isOnActivePath = MorseTreeData.isOnActivePath(node.path, current: activePath)
            let isReachable = MorseTreeData.isReachable(node.path, from: activePath)
            let isPreviewEdge = isPreviewNextNode(node: node, activePath: activePath, preview: previewSymbol)

            // Smooth S-curve branch
            var edgePath = Path()
            edgePath.move(to: from)
            let midY = (from.y + to.y) * 0.5
            edgePath.addCurve(
                to: to,
                control1: CGPoint(x: from.x, y: midY),
                control2: CGPoint(x: to.x, y: midY)
            )

            let symColor = MorseTheme.symbolColor(sym)

            if isOnActivePath {
                // Soft glow under active path
                context.stroke(
                    edgePath,
                    with: .color(symColor.opacity(0.28)),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                context.stroke(
                    edgePath,
                    with: .color(symColor),
                    style: StrokeStyle(lineWidth: 3.2, lineCap: .round)
                )
            } else if isPreviewEdge {
                // Live dashed/glowing preview of the branch you'll take when you release Spacebar!
                context.stroke(
                    edgePath,
                    with: .color(symColor.opacity(0.85)),
                    style: StrokeStyle(lineWidth: 2.8, lineCap: .round, dash: [5, 4])
                )
            } else if isReachable {
                // Remaining possibilities: crisp & tinted toward dit/dah
                let opacity = activePath.isEmpty ? 0.34 : 0.52
                context.stroke(
                    edgePath,
                    with: .color(symColor.opacity(opacity)),
                    style: StrokeStyle(lineWidth: 1.75, lineCap: .round)
                )
            } else {
                // Eliminated / pruned branch
                context.stroke(
                    edgePath,
                    with: .color(inactiveColor),
                    style: StrokeStyle(lineWidth: 1.0, lineCap: .round)
                )
            }

            // Draw subtle · / — edge badges on top 2 levels or active/preview edges
            if node.depth <= 2 || isOnActivePath || isPreviewEdge {
                let labelPoint = cubicPoint(
                    t: 0.5,
                    p0: from,
                    p1: CGPoint(x: from.x, y: midY),
                    p2: CGPoint(x: to.x, y: midY),
                    p3: to
                )
                let badgeOpacity: Double = isOnActivePath || isPreviewEdge ? 1.0 : (isReachable ? 0.65 : 0.2)
                let badgeText = Text(sym.displayGlyph)
                    .font(.system(size: sym == .dit ? 14 : 10, weight: .black, design: .rounded))
                    .foregroundColor(isOnActivePath || isPreviewEdge ? symColor : MorseTheme.inkSecondary(colorScheme).opacity(badgeOpacity))
                context.draw(badgeText, at: CGPoint(x: labelPoint.x + (sym == .dit ? -8 : 8), y: labelPoint.y))
            }
        }

        // Animated traveling spark on the most recently stepped edge
        if sparkProgress < 1.0,
           let stepped = engine.lastSteppedEdge,
           let from = positions[stepped.from],
           let to = positions[stepped.to] {
            let midY = (from.y + to.y) * 0.5
            let pt = cubicPoint(
                t: sparkProgress,
                p0: from,
                p1: CGPoint(x: from.x, y: midY),
                p2: CGPoint(x: to.x, y: midY),
                p3: to
            )
            let sparkColor = MorseTheme.symbolColor(stepped.symbol)
            let halo = CGRect(x: pt.x - 8, y: pt.y - 8, width: 16, height: 16)
            let core = CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)
            context.fill(Path(ellipseIn: halo), with: .color(sparkColor.opacity(0.35)))
            context.fill(Path(ellipseIn: core), with: .color(.white))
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
    let commitProgress: Double
    let isCompact: Bool
    let colorScheme: ColorScheme

    private var diameter: CGFloat {
        if node.depth == 0 { return 38 }
        if isCompact {
            return node.depth >= 5 ? 25 : (node.depth == 4 ? 30 : 35)
        } else {
            return node.depth >= 4 ? 38 : (node.depth == 3 ? 40 : 42)
        }
    }

    private var accentColor: Color {
        if let last = node.lastSymbol {
            return MorseTheme.symbolColor(last)
        }
        return MorseTheme.brassColor
    }

    var body: some View {
        ZStack {
            // Soft outer halo on current node or hover
            if isCurrent || isPreviewTarget {
                Circle()
                    .fill(accentColor.opacity(isCurrent ? 0.24 : 0.18))
                    .frame(width: diameter + 14, height: diameter + 14)
            }

            // Main node disc
            Circle()
                .fill(fillColor)
                .frame(width: diameter, height: diameter)
                .overlay(
                    Circle()
                        .stroke(borderColor, lineWidth: isCurrent ? 2.6 : (isOnPath || isHovered || isPreviewTarget ? 2.0 : 1.2))
                )
                .shadow(
                    color: isCurrent ? accentColor.opacity(0.32) : Color.black.opacity(isReachable ? 0.07 : 0.0),
                    radius: isCurrent ? 7 : 2,
                    y: isCurrent ? 2 : 1
                )

            // Commit countdown ring on current node
            if isCurrent && commitProgress > 0.01 {
                Circle()
                    .trim(from: 0, to: commitProgress)
                    .stroke(
                        accentColor,
                        style: StrokeStyle(lineWidth: 3.0, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: diameter + 6, height: diameter + 6)
            }

            // Node label
            if node.depth == 0 {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(isCurrent ? .white : MorseTheme.brassColor)
            } else if let ch = node.character {
                Text(String(ch))
                    .font(.system(size: fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(textColor)
            } else {
                // Structural intermediate node (used to reach digits)
                Circle()
                    .fill(MorseTheme.inkSecondary(colorScheme).opacity(0.45))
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
            return node.depth >= 5 ? 11.5 : (node.depth == 4 ? 13 : 15)
        }
        return node.depth >= 4 ? 15 : 17
    }

    private var fillColor: Color {
        if isCurrent {
            return accentColor
        }
        if isOnPath {
            return accentColor.opacity(colorScheme == .dark ? 0.28 : 0.16)
        }
        if isPreviewTarget {
            return accentColor.opacity(colorScheme == .dark ? 0.22 : 0.12)
        }
        return MorseTheme.surfaceBackground(colorScheme)
    }

    private var borderColor: Color {
        if isCurrent || isOnPath || isPreviewTarget {
            return accentColor
        }
        if isHovered {
            return accentColor.opacity(0.85)
        }
        return MorseTheme.inkPrimary(colorScheme).opacity(isReachable ? 0.22 : 0.12)
    }

    private var textColor: Color {
        if isCurrent {
            return .white
        }
        return MorseTheme.inkPrimary(colorScheme)
    }

    private var nodeOpacity: Double {
        if isCurrent || isOnPath || isPreviewTarget { return 1.0 }
        if isReachable { return 1.0 }
        return colorScheme == .dark ? 0.20 : 0.18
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
