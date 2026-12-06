/* ==========================================================================
   Dit & Dash — Pocket Morse Transit (Web / iPhone Portrait Edition)
   Pure Vanilla JS · Web Audio Click-Free Sidetone · Portrait Transit SVG
   ========================================================================== */

(() => {
  "use strict";

  // -------------------------------------------------------------------------
  // 1. ITU Morse Data & Helpers
  // -------------------------------------------------------------------------
  const CODE_TO_CHAR = {
    ".": "E", "-": "T",
    "..": "I", ".-": "A", "-.": "N", "--": "M",
    "...": "S", "..-": "U", ".-.": "R", ".--": "W",
    "-..": "D", "-.-": "K", "--.": "G", "---": "O",
    "....": "H", "...-": "V", "..-.": "F", ".-..": "L",
    ".--.": "P", ".---": "J", "-...": "B", "-..-": "X",
    "-.-.": "C", "-.--": "Y", "--..": "Z", "--.-": "Q",
    // Level 5 digits
    ".....": "5", "....-": "4", "...--": "3", "..---": "2", ".----": "1",
    "-....": "6", "--...": "7", "---..": "8", "----.": "9", "-----": "0"
  };

  const PRACTICE_WORDS = [
    "SOS", "HI", "OWL", "CAT", "BEE", "ZAP", "MORSE",
    "SPARK", "HELLO", "JAZZ", "TACO", "ECHO", "BOOP",
    "RADIO", "FOX", "WAVE", "KITE", "PLUM"
  ];

  const WHISPERS = {
    SOS: "Distress signal received. Dispatching pocket lifeboat.",
    HI: "Hello from the other end of the wire!",
    HELLO: "Hello from the other end of the wire!",
    HEY: "Hey right back at you.",
    CQ: "Calling any station — ham operator spotted.",
    MORSE: "Samuel & Alfred approve.",
    BEEP: "Boop.",
    BOOP: "Beep.",
    CAT: "A telegraph cat walks across the paddle.",
    OWL: "Hoo-dit-dah!",
    COFFEE: "Essential telegraph fuel.",
    "42": "Answer to life, the universe, and dots & dashes."
  };

  function toGlyphs(rawPath) {
    return [...rawPath].map((c) => (c === "." ? "·" : "—")).join(" ");
  }

  function toCompactGlyphs(rawPath) {
    return [...rawPath].map((c) => (c === "." ? "·" : "—")).join("");
  }

  function buildTreeNodes(maxDepth) {
    const validPrefixes = new Set([""]);
    for (const raw of Object.keys(CODE_TO_CHAR)) {
      if (raw.length <= maxDepth) {
        for (let len = 1; len <= raw.length; len++) {
          validPrefixes.add(raw.slice(0, len));
        }
      }
    }

    const nodes = [];
    function walk(raw, minX, maxX) {
      if (!validPrefixes.has(raw)) return;
      const midX = (minX + maxX) / 2;
      nodes.push({
        id: raw || "ROOT",
        raw,
        char: CODE_TO_CHAR[raw] || null,
        normX: midX,
        depth: raw.length,
        parentID: raw.length === 0 ? null : (raw.slice(0, -1) || "ROOT"),
        lastSym: raw.length === 0 ? null : raw[raw.length - 1]
      });
      if (raw.length < maxDepth) {
        walk(raw + ".", minX, midX);
        walk(raw + "-", midX, maxX);
      }
    }
    walk("", 0, 1);
    return nodes;
  }

  // -------------------------------------------------------------------------
  // 2. Click-Free Web Audio CW Sidetone Synthesizer
  // -------------------------------------------------------------------------
  class MorseSynth {
    constructor() {
      this.ctx = null;
      this.masterGain = null;
      this.osc1 = null;
      this.osc2 = null;
      this.freq = 620;
      this.muted = false;
      this.toneActive = false;
    }

    unlock() {
      if ("audioSession" in navigator && navigator.audioSession) {
        try {
          navigator.audioSession.type = "playback";
        } catch (_) {}
      }
      if (!this.ctx) {
        const AudioCtx = window.AudioContext || window.webkitAudioContext;
        if (!AudioCtx) return;
        this.ctx = new AudioCtx();

        this.masterGain = this.ctx.createGain();
        this.masterGain.gain.value = 0;
        this.masterGain.connect(this.ctx.destination);

        this.osc1 = this.ctx.createOscillator();
        this.osc1.type = "sine";
        this.osc1.frequency.value = this.freq;

        this.osc2 = this.ctx.createOscillator();
        this.osc2.type = "sine";
        this.osc2.frequency.value = this.freq * 2;

        const harmGain = this.ctx.createGain();
        harmGain.gain.value = 0.06;

        this.osc1.connect(this.masterGain);
        this.osc2.connect(harmGain);
        harmGain.connect(this.masterGain);

        this.osc1.start();
        this.osc2.start();
      }
      if (this.ctx && this.ctx.state === "suspended") {
        this.ctx.resume().catch(() => {});
      }
    }

    setTone(active) {
      this.toneActive = active;
      if (active) this.unlock();
      if (!this.ctx || !this.masterGain) return;

      const now = this.ctx.currentTime;
      const target = active && !this.muted ? 0.22 : 0.0;
      this.masterGain.gain.cancelScheduledValues(now);
      this.masterGain.gain.setTargetAtTime(target, now, 0.0045);
    }

    setFrequency(hz) {
      this.freq = hz;
      if (!this.ctx || !this.osc1 || !this.osc2) return;
      const now = this.ctx.currentTime;
      this.osc1.frequency.setTargetAtTime(hz, now, 0.01);
      this.osc2.frequency.setTargetAtTime(hz * 2, now, 0.01);
    }

    setMuted(muted) {
      this.muted = muted;
      if (muted && this.masterGain && this.ctx) {
        this.masterGain.gain.setTargetAtTime(0, this.ctx.currentTime, 0.004);
      } else if (!muted && this.toneActive) {
        this.setTone(true);
      }
    }

    playCommitTick(isSuccess = true) {
      if (this.muted) return;
      this.unlock();
      if (!this.ctx) return;

      const now = this.ctx.currentTime;
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.type = "sine";
      osc.frequency.value = isSuccess ? 987.77 : 310;

      const dur = isSuccess ? 0.055 : 0.08;
      gain.gain.setValueAtTime(0.0001, now);
      gain.gain.linearRampToValueAtTime(0.075, now + 0.006);
      gain.gain.exponentialRampToValueAtTime(0.0001, now + dur);

      osc.connect(gain);
      gain.connect(this.ctx.destination);
      osc.start(now);
      osc.stop(now + dur + 0.01);
    }
  }

  function pulseHaptic(ms = 10) {
    if (navigator.vibrate) {
      try { navigator.vibrate(ms); } catch (_) {}
    }
  }

  // -------------------------------------------------------------------------
  // 3. DOM Elements & App State
  // -------------------------------------------------------------------------
  const synth = new MorseSynth();

  const dom = {
    digitsToggleBtn: document.getElementById("digitsToggleBtn"),
    muteBtn: document.getElementById("muteBtn"),
    iconSoundOn: document.getElementById("iconSoundOn"),
    iconSoundOff: document.getElementById("iconSoundOff"),
    settingsBtn: document.getElementById("settingsBtn"),
    settingsDialog: document.getElementById("settingsDialog"),
    wpmSlider: document.getElementById("wpmSlider"),
    wpmOutput: document.getElementById("wpmOutput"),
    toneSlider: document.getElementById("toneSlider"),
    toneOutput: document.getElementById("toneOutput"),
    promptsCheck: document.getElementById("promptsCheck"),
    practiceBar: document.getElementById("practiceBar"),
    practiceLetters: document.getElementById("practiceLetters"),
    nextPromptBtn: document.getElementById("nextPromptBtn"),
    closePromptBtn: document.getElementById("closePromptBtn"),
    tapeScroller: document.getElementById("tapeScroller"),
    tapeTrack: document.getElementById("tapeTrack"),
    tapeActions: document.getElementById("tapeActions"),
    playPhraseBtn: document.getElementById("playPhraseBtn"),
    iconPlay: document.getElementById("iconPlay"),
    iconStop: document.getElementById("iconStop"),
    copyPhraseBtn: document.getElementById("copyPhraseBtn"),
    iconCopy: document.getElementById("iconCopy"),
    iconCopied: document.getElementById("iconCopied"),
    treeCard: document.getElementById("treeCard"),
    treeSvg: document.getElementById("treeSvg"),
    edgesLayer: document.getElementById("edgesLayer"),
    badgesLayer: document.getElementById("badgesLayer"),
    sparkLayer: document.getElementById("sparkLayer"),
    nodesLayer: document.getElementById("nodesLayer"),
    treeToast: document.getElementById("treeToast"),
    toastDot: document.getElementById("toastDot"),
    toastText: document.getElementById("toastText"),
    junctionLeft: document.getElementById("junctionLeft"),
    junctionRight: document.getElementById("junctionRight"),
    nextDitLabel: document.getElementById("nextDitLabel"),
    nextDahLabel: document.getElementById("nextDahLabel"),
    currentStationLabel: document.getElementById("currentStationLabel"),
    currentCodeLabel: document.getElementById("currentCodeLabel"),
    ditBtn: document.getElementById("ditBtn"),
    dahBtn: document.getElementById("dahBtn"),
    gapBtn: document.getElementById("gapBtn"),
    undoBtn: document.getElementById("undoBtn"),
    undoFill: document.getElementById("undoFill"),
    undoLabel: document.getElementById("undoLabel"),
    paddleBtn: document.getElementById("paddleBtn"),
    pilotLamp: document.getElementById("pilotLamp"),
    paddleTitle: document.getElementById("paddleTitle"),
    paddleHint: document.getElementById("paddleHint"),
    paddleGaugeFill: document.getElementById("paddleGaugeFill"),
    whisperLine: document.getElementById("whisperLine")
  };

  const state = {
    currentPath: "",
    phraseTokens: [], // { id, char, code }
    showDigits: false,
    wpm: 11,
    freq: 620,
    muted: false,
    practiceEnabled: true,
    practiceIndex: 0,

    isManualDown: false,
    manualStartMs: 0,
    manualRaf: 0,
    liveManualSym: ".",

    activeTimedSym: null,
    timedToneTimer: 0,

    commitRaf: 0,
    commitStartMs: 0,
    commitWaitMs: 0,
    commitProgress: 0,
    wordSpaceTimer: 0,

    isUndoHeld: false,
    undoStartMs: 0,
    undoRaf: 0,
    undoDidReset: false,

    isPlayingBack: false,
    playingTokenId: null,
    playbackAbort: null,

    nodes: [],
    positions: new Map(),
    edgeElements: new Map(),
    toastTimer: 0,
    toastHideTimer: 0
  };

  function ditMs() {
    return (1.2 / Math.max(5, state.wpm)) * 1000;
  }

  function dahThresholdMs() {
    return ditMs() * 2.0;
  }

  function commitDelayMs() {
    return Math.max(680, ditMs() * 5.2);
  }

  function wordSpaceDelayMs() {
    return Math.max(1250, ditMs() * 9.0);
  }

  function maxDepth() {
    return state.showDigits ? 5 : 4;
  }

  // -------------------------------------------------------------------------
  // 4. Portrait Staggered Bus-Route SVG Layout & Rendering
  // -------------------------------------------------------------------------
  const SVG_NS = "http://www.w3.org/2000/svg";

  function svgEl(tag, attrs = {}) {
    const el = document.createElementNS(SVG_NS, tag);
    for (const [k, v] of Object.entries(attrs)) {
      el.setAttribute(k, String(v));
    }
    return el;
  }

  function computePortraitPositions(nodes, depthMax) {
    const width = 380;
    const height = depthMax >= 5 ? 430 : 400;
    dom.treeSvg.setAttribute("viewBox", `0 0 ${width} ${height}`);

    const padX = depthMax >= 5 ? 16 : 20;
    const usableW = width - padX * 2;

    // Carefully tuned vertical tiers + staggered leaf rows so 26 (or 36) stations
    // never collide on a narrow iPhone portrait viewport!
    const map = new Map();
    for (const node of nodes) {
      const x = padX + node.normX * usableW;
      let y = 30;
      if (depthMax === 4) {
        if (node.depth === 0) y = 30;
        else if (node.depth === 1) y = 96;
        else if (node.depth === 2) y = 166;
        else if (node.depth === 3) y = 240;
        else if (node.depth === 4) {
          y = node.lastSym === "." ? 314 : 352;
        }
      } else {
        if (node.depth === 0) y = 26;
        else if (node.depth === 1) y = 80;
        else if (node.depth === 2) y = 138;
        else if (node.depth === 3) y = 200;
        else if (node.depth === 4) {
          y = node.lastSym === "." ? 264 : 298;
        } else {
          y = node.lastSym === "." ? 356 : 388;
        }
      }
      map.set(node.id, { x, y });
    }
    return map;
  }

  function buildTransitPathD(from, to, targetDepth, depthMax) {
    // Place horizontal corridor cleanly above staggered tiers
    let turnY = from.y + (to.y - from.y) * 0.45;
    if (targetDepth >= 4) {
      turnY = from.y + (depthMax >= 5 ? 30 : 34);
    }

    const dx = to.x - from.x;
    const absDx = Math.abs(dx);
    const dirX = dx >= 0 ? 1 : -1;
    const dy1 = Math.max(2, turnY - from.y);
    const dy2 = Math.max(2, to.y - turnY);
    const r = Math.min(12, absDx * 0.42, dy1 * 0.45, dy2 * 0.45);

    if (r < 1.5) {
      return {
        d: `M ${from.x} ${from.y} L ${from.x} ${turnY} L ${to.x} ${turnY} L ${to.x} ${to.y}`,
        turnY
      };
    }

    return {
      d: [
        `M ${from.x.toFixed(1)} ${from.y.toFixed(1)}`,
        `L ${from.x.toFixed(1)} ${(turnY - r).toFixed(1)}`,
        `Q ${from.x.toFixed(1)} ${turnY.toFixed(1)} ${(from.x + dirX * r).toFixed(1)} ${turnY.toFixed(1)}`,
        `L ${(to.x - dirX * r).toFixed(1)} ${turnY.toFixed(1)}`,
        `Q ${to.x.toFixed(1)} ${turnY.toFixed(1)} ${to.x.toFixed(1)} ${(turnY + r).toFixed(1)}`,
        `L ${to.x.toFixed(1)} ${to.y.toFixed(1)}`
      ].join(" "),
      turnY
    };
  }

  function rebuildTreeDOM() {
    const depthMax = maxDepth();
    state.nodes = buildTreeNodes(depthMax);
    state.positions = computePortraitPositions(state.nodes, depthMax);
    state.edgeElements.clear();

    dom.edgesLayer.replaceChildren();
    dom.badgesLayer.replaceChildren();
    dom.nodesLayer.replaceChildren();

    // Create edge paths (casing + main line)
    for (const node of state.nodes) {
      if (!node.parentID) continue;
      const from = state.positions.get(node.parentID);
      const to = state.positions.get(node.id);
      const { d, turnY } = buildTransitPathD(from, to, node.depth, depthMax);

      const casing = svgEl("path", {
        d,
        fill: "none",
        stroke: "var(--bg-surface)",
        "stroke-width": "8.5",
        "stroke-linecap": "round",
        "stroke-linejoin": "round",
        opacity: "0"
      });

      const stroke = svgEl("path", {
        d,
        fill: "none",
        "stroke-linecap": "round",
        "stroke-linejoin": "round"
      });

      dom.edgesLayer.appendChild(casing);
      dom.edgesLayer.appendChild(stroke);

      // Route · / — badge above horizontal corridor
      const badge = svgEl("text", {
        x: ((from.x + to.x) / 2).toFixed(1),
        y: (turnY - 9).toFixed(1),
        "text-anchor": "middle",
        "font-weight": "900",
        "font-size": node.lastSym === "." ? "15" : "11"
      });
      badge.textContent = node.lastSym === "." ? "·" : "—";
      dom.badgesLayer.appendChild(badge);

      state.edgeElements.set(node.id, { casing, stroke, badge, node });
    }

    // Create station nodes
    for (const node of state.nodes) {
      const pos = state.positions.get(node.id);
      const r = getNodeRadius(node.depth, depthMax);
      const g = svgEl("g", {
        class: "station-group",
        "data-id": node.id,
        role: "button",
        tabindex: node.depth === 0 ? "-1" : "0",
        "aria-label": node.char
          ? `Station ${node.char}, ${toGlyphs(node.raw)}`
          : (node.depth === 0 ? "Start station" : `Branch ${toGlyphs(node.raw)}`)
      });

      // Soft outer halo ring for active/preview state
      const halo = svgEl("circle", {
        cx: pos.x.toFixed(1),
        cy: pos.y.toFixed(1),
        r: (r + 5.5).toFixed(1),
        fill: "none",
        opacity: "0"
      });

      const disc = svgEl("circle", {
        class: "station-disc",
        cx: pos.x.toFixed(1),
        cy: pos.y.toFixed(1),
        r: r.toFixed(1)
      });

      // Commit countdown ring
      const ringR = r + 3.5;
      const circum = 2 * Math.PI * ringR;
      const commitRing = svgEl("circle", {
        cx: pos.x.toFixed(1),
        cy: pos.y.toFixed(1),
        r: ringR.toFixed(1),
        fill: "none",
        "stroke-width": "2.4",
        "stroke-linecap": "round",
        "stroke-dasharray": circum.toFixed(2),
        "stroke-dashoffset": circum.toFixed(2),
        transform: `rotate(-90 ${pos.x.toFixed(1)} ${pos.y.toFixed(1)})`,
        opacity: "0"
      });

      g.appendChild(halo);
      g.appendChild(disc);
      g.appendChild(commitRing);

      if (node.depth === 0) {
        const hubDot = svgEl("circle", {
          cx: pos.x.toFixed(1),
          cy: pos.y.toFixed(1),
          r: "4.2",
          fill: "var(--brass)"
        });
        g.appendChild(hubDot);
      } else if (node.char) {
        const label = svgEl("text", {
          class: "station-label",
          x: pos.x.toFixed(1),
          y: pos.y.toFixed(1),
          "font-size": getNodeFontSize(node.depth, depthMax)
        });
        label.textContent = node.char;
        g.appendChild(label);
      } else {
        const subDot = svgEl("circle", {
          cx: pos.x.toFixed(1),
          cy: pos.y.toFixed(1),
          r: "2.5",
          fill: "var(--ink-secondary)"
        });
        g.appendChild(subDot);
      }

      if (node.depth > 0) {
        g.addEventListener("click", () => demonstrateNode(node));
        g.addEventListener("keydown", (e) => {
          if (e.key === "Enter" || e.key === " ") {
            e.preventDefault();
            demonstrateNode(node);
          }
        });
      }

      node._els = { g, halo, disc, commitRing, circum };
      dom.nodesLayer.appendChild(g);
    }

    syncTreeVisuals();
  }

  function getNodeRadius(depth, depthMax) {
    if (depth === 0) return 15;
    if (depthMax >= 5) {
      if (depth >= 5) return 11.5;
      if (depth === 4) return 13;
      return 14.5;
    }
    if (depth >= 4) return 14.5;
    if (depth === 3) return 15.5;
    return 16.5;
  }

  function getNodeFontSize(depth, depthMax) {
    if (depthMax >= 5) {
      if (depth >= 5) return "11.5";
      if (depth === 4) return "13";
      return "14.5";
    }
    return depth >= 4 ? "14" : "15.5";
  }

  function isOnActivePath(raw, active) {
    return raw.length <= active.length && active.startsWith(raw);
  }

  function isReachable(raw, active) {
    return raw.length >= active.length && raw.startsWith(active);
  }

  function syncTreeVisuals() {
    const active = state.currentPath;
    const previewSym = state.isManualDown ? state.liveManualSym : null;
    const previewRaw = previewSym ? active + previewSym : null;

    // Update edges
    for (const [id, item] of state.edgeElements.entries()) {
      const { casing, stroke, badge, node } = item;
      const symColor = node.lastSym === "." ? "var(--dit)" : "var(--dah)";
      const onPath = isOnActivePath(node.raw, active);
      const reachable = isReachable(node.raw, active);
      const isPreview = previewRaw === node.raw;

      stroke.removeAttribute("stroke-dasharray");

      if (onPath) {
        casing.setAttribute("opacity", "1");
        stroke.setAttribute("stroke", symColor);
        stroke.setAttribute("stroke-width", "5.2");
        stroke.setAttribute("opacity", "1");
        // Keep active edges painted on top
        dom.edgesLayer.appendChild(casing);
        dom.edgesLayer.appendChild(stroke);
      } else if (isPreview) {
        casing.setAttribute("opacity", "0");
        stroke.setAttribute("stroke", symColor);
        stroke.setAttribute("stroke-width", "4.4");
        stroke.setAttribute("stroke-dasharray", "6 5");
        stroke.setAttribute("opacity", "0.92");
      } else if (reachable) {
        casing.setAttribute("opacity", "0");
        stroke.setAttribute("stroke", symColor);
        stroke.setAttribute("stroke-width", "3.4");
        stroke.setAttribute("opacity", active.length === 0 ? "0.52" : "0.72");
      } else {
        casing.setAttribute("opacity", "0");
        stroke.setAttribute("stroke", "var(--inactive-edge)");
        stroke.setAttribute("stroke-width", "2.2");
        stroke.setAttribute("opacity", "1");
      }

      const showBadge = node.depth <= 2 || onPath || isPreview;
      if (showBadge) {
        badge.setAttribute("opacity", onPath || isPreview ? "1" : (reachable ? "0.8" : "0.2"));
        badge.setAttribute("fill", onPath || isPreview ? symColor : "var(--ink-secondary)");
      } else {
        badge.setAttribute("opacity", "0");
      }
    }

    // Update station nodes
    for (const node of state.nodes) {
      const { g, halo, disc, commitRing, circum } = node._els;
      const isCurrent = node.raw === active;
      const onPath = isOnActivePath(node.raw, active);
      const reachable = isReachable(node.raw, active);
      const isPreview = previewRaw === node.raw;
      const accent = node.lastSym
        ? (node.lastSym === "." ? "var(--dit)" : "var(--dah)")
        : "var(--brass)";
      const softFill = node.lastSym
        ? (node.lastSym === "." ? "var(--dit-soft)" : "var(--dah-soft)")
        : "var(--bg-surface)";

      g.classList.toggle("is-current", isCurrent);
      g.classList.toggle("is-eliminated", !reachable && !onPath && !isPreview);

      if (isCurrent || isPreview) {
        halo.setAttribute("fill", accent);
        halo.setAttribute("opacity", isCurrent ? "0.18" : "0.12");
      } else {
        halo.setAttribute("opacity", "0");
      }

      if (isCurrent) {
        disc.setAttribute("fill", accent);
        disc.setAttribute("stroke", accent);
        disc.setAttribute("stroke-width", "2.6");
      } else if (onPath || isPreview) {
        disc.setAttribute("fill", softFill);
        disc.setAttribute("stroke", accent);
        disc.setAttribute("stroke-width", "2.3");
      } else {
        disc.setAttribute("fill", "var(--bg-surface)");
        disc.setAttribute("stroke", reachable ? accent : "var(--border-subtle)");
        disc.setAttribute("stroke-width", reachable ? "2.0" : "1.5");
      }

      const label = g.querySelector(".station-label");
      if (label) {
        label.setAttribute("fill", isCurrent ? "var(--active-node-ink)" : "var(--ink-primary)");
      }

      if (!isCurrent || state.commitProgress <= 0.01) {
        commitRing.setAttribute("opacity", "0");
      } else {
        commitRing.setAttribute("stroke", "var(--ink-primary)");
        commitRing.setAttribute("opacity", "0.85");
        commitRing.setAttribute(
          "stroke-dashoffset",
          (circum * (1 - state.commitProgress)).toFixed(2)
        );
      }
    }

    syncJunctionSign();
  }

  function syncJunctionSign() {
    const active = state.currentPath;
    const curChar = CODE_TO_CHAR[active];
    if (!active) {
      dom.currentStationLabel.textContent = "START";
      dom.currentCodeLabel.textContent = "root";
    } else {
      dom.currentStationLabel.textContent = curChar || "···";
      dom.currentCodeLabel.textContent = toCompactGlyphs(active);
    }

    const ditChild = state.nodes.find((n) => n.raw === active + ".");
    const dahChild = state.nodes.find((n) => n.raw === active + "-");

    dom.junctionLeft.classList.toggle("is-dead", !ditChild);
    dom.junctionRight.classList.toggle("is-dead", !dahChild);
    dom.nextDitLabel.textContent = ditChild ? (ditChild.char || "···") : "—";
    dom.nextDahLabel.textContent = dahChild ? (dahChild.char || "···") : "—";
  }

  function animateCourierSpark(targetId, sym) {
    const edge = state.edgeElements.get(targetId);
    if (!edge) return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    const pathEl = edge.stroke;
    const totalLen = pathEl.getTotalLength();
    if (!totalLen) return;

    const color = sym === "." ? "var(--dit)" : "var(--dah)";
    const halo = svgEl("circle", { r: "6.5", fill: color, opacity: "0.45" });
    const core = svgEl("circle", { r: "3.4", fill: "#ffffff" });
    dom.sparkLayer.replaceChildren(halo, core);

    const start = performance.now();
    const duration = 220;

    function tick(now) {
      const t = Math.min(1, (now - start) / duration);
      const ease = 1 - Math.pow(1 - t, 2);
      const pt = pathEl.getPointAtLength(ease * totalLen);
      halo.setAttribute("cx", pt.x.toFixed(1));
      halo.setAttribute("cy", pt.y.toFixed(1));
      core.setAttribute("cx", pt.x.toFixed(1));
      core.setAttribute("cy", pt.y.toFixed(1));
      if (t < 1) {
        requestAnimationFrame(tick);
      } else {
        dom.sparkLayer.replaceChildren();
      }
    }
    requestAnimationFrame(tick);
  }

  // -------------------------------------------------------------------------
  // 5. Transient Toast & Phrase Tape Rendering
  // -------------------------------------------------------------------------
  function showToast(msg, accentCss = "var(--brass)", durationMs = 2300) {
    clearTimeout(state.toastTimer);
    clearTimeout(state.toastHideTimer);
    dom.toastText.textContent = msg;
    dom.toastDot.style.background = accentCss;
    dom.treeToast.hidden = false;
    dom.treeToast.classList.remove("is-fading");

    state.toastTimer = setTimeout(() => {
      dom.treeToast.classList.add("is-fading");
      state.toastHideTimer = setTimeout(() => {
        dom.treeToast.hidden = true;
      }, 280);
    }, durationMs);
  }

  function renderTape() {
    dom.tapeTrack.replaceChildren();

    if (state.phraseTokens.length === 0 && !state.currentPath) {
      const ph = document.createElement("span");
      ph.className = "tape-placeholder";
      ph.textContent = "Tap dots & dashes to stamp tape…";
      dom.tapeTrack.appendChild(ph);
    } else {
      for (const token of state.phraseTokens) {
        if (token.char === " ") {
          const gap = document.createElement("span");
          gap.className = "stamp-gap";
          dom.tapeTrack.appendChild(gap);
        } else {
          const tile = document.createElement("div");
          tile.className = "stamp-tile" + (state.playingTokenId === token.id ? " is-playing" : "");
          const ch = document.createElement("span");
          ch.className = "stamp-char";
          ch.textContent = token.char;
          const code = document.createElement("span");
          code.className = "stamp-code";
          code.textContent = toCompactGlyphs(token.code);
          tile.append(ch, code);
          dom.tapeTrack.appendChild(tile);
        }
      }

      if (state.currentPath) {
        const isDah = state.currentPath.endsWith("-");
        const pending = document.createElement("div");
        pending.className = "pending-tile" + (isDah ? " is-dah" : "");
        pending.style.color = isDah ? "var(--dah)" : "var(--dit)";

        const ch = document.createElement("span");
        ch.className = "stamp-char";
        ch.style.color = "inherit";
        ch.textContent = CODE_TO_CHAR[state.currentPath] || "?";

        const code = document.createElement("span");
        code.className = "stamp-code";
        code.textContent = toCompactGlyphs(state.currentPath);

        const bar = document.createElement("div");
        bar.className = "pending-bar";
        const barFill = document.createElement("div");
        barFill.className = "pending-bar-fill";
        barFill.id = "livePendingBarFill";
        barFill.style.inlineSize = `${(state.commitProgress * 100).toFixed(1)}%`;
        bar.appendChild(barFill);

        pending.append(ch, code, bar);
        dom.tapeTrack.appendChild(pending);
      }
    }

    dom.tapeActions.hidden = state.phraseTokens.length === 0;
    requestAnimationFrame(() => {
      dom.tapeScroller.scrollLeft = dom.tapeScroller.scrollWidth;
    });
    renderPracticeBar();
  }

  function renderPracticeBar() {
    dom.practiceBar.hidden = !state.practiceEnabled;
    if (!state.practiceEnabled) return;

    const target = PRACTICE_WORDS[state.practiceIndex % PRACTICE_WORDS.length];
    const typed = state.phraseTokens.map((t) => t.char).join("").replace(/\s+/g, "").toUpperCase();

    let matched = 0;
    if (typed.endsWith(target)) {
      matched = target.length;
    } else {
      for (let len = Math.min(typed.length, target.length); len >= 1; len--) {
        if (typed.slice(-len) === target.slice(0, len)) {
          matched = len;
          break;
        }
      }
    }

    dom.practiceLetters.replaceChildren();
    [...target].forEach((ch, idx) => {
      const span = document.createElement("span");
      span.className = "practice-tile" +
        (idx < matched ? " is-done" : (idx === matched ? " is-next" : ""));
      span.textContent = ch;
      dom.practiceLetters.appendChild(span);
    });
  }

  // -------------------------------------------------------------------------
  // 6. Core Morse Engine Actions (Manual Key, Timed Dit/Dah, Undo/Reset)
  // -------------------------------------------------------------------------
  function cancelCommitAndWordTimers() {
    cancelAnimationFrame(state.commitRaf);
    clearTimeout(state.wordSpaceTimer);
    state.commitProgress = 0;
  }

  function scheduleAutoCommit(initialWaitMs = 0) {
    cancelCommitAndWordTimers();
    if (!state.currentPath) return;

    state.commitStartMs = performance.now();
    state.commitWaitMs = initialWaitMs;
    const totalMs = commitDelayMs();

    function step(now) {
      const elapsed = now - state.commitStartMs - state.commitWaitMs;
      if (elapsed < 0) {
        state.commitRaf = requestAnimationFrame(step);
        return;
      }
      const p = Math.min(1, elapsed / totalMs);
      state.commitProgress = p;

      // Lightweight ring + bar update
      const liveBar = document.getElementById("livePendingBarFill");
      if (liveBar) liveBar.style.inlineSize = `${(p * 100).toFixed(1)}%`;

      const curNode = state.nodes.find((n) => n.raw === state.currentPath);
      if (curNode && curNode._els) {
        const { commitRing, circum } = curNode._els;
        commitRing.setAttribute("stroke", "var(--ink-primary)");
        commitRing.setAttribute("opacity", "0.85");
        commitRing.setAttribute("stroke-dashoffset", (circum * (1 - p)).toFixed(2));
      }

      if (p < 1) {
        state.commitRaf = requestAnimationFrame(step);
      } else {
        commitCurrentPath();
      }
    }
    state.commitRaf = requestAnimationFrame(step);
  }

  function appendSymbol(sym, toneDurationMs = 0) {
    const nextRaw = state.currentPath + sym;
    const exists = state.nodes.some((n) => n.raw === nextRaw);

    if (exists) {
      state.currentPath = nextRaw;
      animateCourierSpark(nextRaw, sym);

      const remaining = state.nodes.filter((n) => n.char && isReachable(n.raw, nextRaw)).length;
      const curChar = CODE_TO_CHAR[nextRaw];
      const accent = sym === "." ? "var(--dit)" : "var(--dah)";
      showToast(
        curChar ? `At ${curChar}  ·  ${remaining} reachable` : `${remaining} reachable`,
        accent,
        2100
      );
      setWhisper(
        curChar
          ? (remaining <= 1 ? `Narrowed down to ${curChar}!` : `Perched on ${curChar} · ${remaining} left`)
          : `${remaining} stations ahead…`
      );
      syncTreeVisuals();
      renderTape();
      scheduleAutoCommit(toneDurationMs);
    } else {
      triggerShake();
      synth.playCommitTick(false);
      pulseHaptic(18);
      setWhisper(
        state.currentPath.length >= maxDepth() && !state.showDigits
          ? "End of the line! Pause to stamp, or tap +0–9."
          : "Uncharted branch! Pause to stamp, or tap ⌫."
      );
      scheduleAutoCommit(toneDurationMs);
    }
  }

  function commitCurrentPath() {
    cancelCommitAndWordTimers();
    if (!state.currentPath) return;

    const ch = CODE_TO_CHAR[state.currentPath];
    if (ch) {
      state.phraseTokens.push({
        id: crypto.randomUUID ? crypto.randomUUID() : String(Date.now() + Math.random()),
        char: ch,
        code: state.currentPath
      });
      state.currentPath = "";
      synth.playCommitTick(true);
      pulseHaptic(10);

      syncTreeVisuals();
      renderTape();

      // Check practice match
      if (state.practiceEnabled) {
        const target = PRACTICE_WORDS[state.practiceIndex % PRACTICE_WORDS.length];
        const typed = state.phraseTokens.map((t) => t.char).join("").replace(/\s+/g, "").toUpperCase();
        if (typed.endsWith(target)) {
          showToast(`Nice! Completed "${target}"`, "var(--success)", 2200);
          setWhisper(`Stamped "${target}" — next word queued!`);
          const matchedIndex = state.practiceIndex;
          setTimeout(() => {
            if (state.practiceIndex === matchedIndex) {
              state.practiceIndex = (state.practiceIndex + 1) % PRACTICE_WORDS.length;
              renderPracticeBar();
            }
          }, 1200);
          scheduleWordSpace();
          return;
        }
      }

      const fullPhrase = state.phraseTokens.map((t) => t.char).join("").trim().toUpperCase();
      if (WHISPERS[fullPhrase]) {
        setWhisper(WHISPERS[fullPhrase]);
      } else {
        setWhisper(`Stamped ${ch} onto the tape.`);
      }
      scheduleWordSpace();
    } else {
      triggerShake();
      synth.playCommitTick(false);
      state.currentPath = "";
      syncTreeVisuals();
      renderTape();
      setWhisper("No station on that spur — try again.");
    }
  }

  function scheduleWordSpace() {
    clearTimeout(state.wordSpaceTimer);
    const last = state.phraseTokens[state.phraseTokens.length - 1];
    if (!last || last.char === " ") return;

    state.wordSpaceTimer = setTimeout(() => {
      const tail = state.phraseTokens[state.phraseTokens.length - 1];
      if (!state.currentPath && !state.isManualDown && tail && tail.char !== " ") {
        state.phraseTokens.push({ id: String(Date.now()), char: " ", code: "" });
        renderTape();
      }
    }, wordSpaceDelayMs());
  }

  // Manual Key (Thumb Paddle / Spacebar)
  function beginManualKey() {
    if (state.isManualDown) return;
    stopPlayback();
    cancelCommitAndWordTimers();
    clearTimeout(state.timedToneTimer);
    setTimedKeycapHighlight(null);

    state.isManualDown = true;
    state.manualStartMs = performance.now();
    state.liveManualSym = ".";

    synth.setTone(true);
    pulseHaptic(8);
    updatePaddleUI(0);
    syncTreeVisuals();

    function loop(now) {
      if (!state.isManualDown) return;
      const elapsed = now - state.manualStartMs;
      const prevSym = state.liveManualSym;
      state.liveManualSym = elapsed >= dahThresholdMs() ? "-" : ".";
      if (prevSym !== state.liveManualSym) {
        pulseHaptic(12);
        syncTreeVisuals();
      }
      updatePaddleUI(elapsed);
      state.manualRaf = requestAnimationFrame(loop);
    }
    state.manualRaf = requestAnimationFrame(loop);
  }

  function endManualKey() {
    if (!state.isManualDown) return;
    const elapsed = performance.now() - state.manualStartMs;
    state.isManualDown = false;
    cancelAnimationFrame(state.manualRaf);
    synth.setTone(false);

    const sym = elapsed >= dahThresholdMs() ? "-" : ".";
    resetPaddleUI();
    appendSymbol(sym, 0);
  }

  function updatePaddleUI(elapsedMs) {
    const isDah = elapsedMs >= dahThresholdMs();
    const ratio = Math.min(1.5, elapsedMs / Math.max(40, dahThresholdMs()));
    dom.paddleBtn.classList.add("is-down");
    dom.paddleBtn.classList.toggle("is-dit", !isDah);
    dom.paddleBtn.classList.toggle("is-dah", isDah);
    dom.pilotLamp.className = "pilot-lamp " + (isDah ? "is-on-dah" : "is-on-dit");
    dom.paddleTitle.textContent = isDah ? "DAH (—)" : "DIT (·)";
    dom.paddleGaugeFill.style.inlineSize = `${Math.max(4, (ratio / 1.5) * 100).toFixed(1)}%`;
  }

  function resetPaddleUI() {
    dom.paddleBtn.classList.remove("is-down", "is-dit", "is-dah");
    dom.pilotLamp.className = "pilot-lamp";
    dom.paddleTitle.textContent = "TELEGRAPH KEY";
    dom.paddleGaugeFill.style.inlineSize = "0%";
  }

  // Timed Dit (.) & Dah (-)
  function emitTimedSymbol(sym) {
    if (state.isManualDown) return;
    stopPlayback();
    cancelCommitAndWordTimers();

    const durationMs = (sym === "." ? 1 : 3) * ditMs();
    pulseHaptic(sym === "." ? 8 : 14);
    appendSymbol(sym, durationMs);

    clearTimeout(state.timedToneTimer);
    setTimedKeycapHighlight(sym);
    dom.pilotLamp.className = "pilot-lamp " + (sym === "." ? "is-on-dit" : "is-on-dah");
    synth.setTone(true);

    state.timedToneTimer = setTimeout(() => {
      if (!state.isManualDown) {
        synth.setTone(false);
        dom.pilotLamp.className = "pilot-lamp";
      }
      setTimedKeycapHighlight(null);
    }, durationMs);
  }

  function setTimedKeycapHighlight(sym) {
    state.activeTimedSym = sym;
    dom.ditBtn.classList.toggle("is-active", sym === ".");
    dom.dahBtn.classList.toggle("is-active", sym === "-");
  }

  // Word Gap
  function insertWordGap() {
    stopPlayback();
    if (state.currentPath) {
      commitCurrentPath();
    }
    cancelCommitAndWordTimers();
    const last = state.phraseTokens[state.phraseTokens.length - 1];
    if (last && last.char !== " ") {
      state.phraseTokens.push({ id: String(Date.now()), char: " ", code: "" });
      renderTape();
      setWhisper("Word gap added.");
    }
  }

  // Short-press Undo & Long-press Reset
  const UNDO_RESET_MS = 650;

  function beginUndo() {
    if (state.isUndoHeld) return;
    stopPlayback();
    state.isUndoHeld = true;
    state.undoDidReset = false;
    state.undoStartMs = performance.now();
    dom.undoBtn.classList.add("is-holding");
    dom.undoLabel.textContent = "Clear…";
    setWhisper("Keep holding ⌫ to wipe the tape…", true);

    function tick(now) {
      if (!state.isUndoHeld) return;
      const p = Math.min(1, (now - state.undoStartMs) / UNDO_RESET_MS);
      dom.undoFill.style.blockSize = `${(p * 100).toFixed(1)}%`;
      if (p >= 1 && !state.undoDidReset) {
        state.undoDidReset = true;
        resetPhrase();
      } else if (p < 1) {
        state.undoRaf = requestAnimationFrame(tick);
      }
    }
    state.undoRaf = requestAnimationFrame(tick);
  }

  function endUndo() {
    if (!state.isUndoHeld) return;
    const didReset = state.undoDidReset;
    state.isUndoHeld = false;
    cancelAnimationFrame(state.undoRaf);
    dom.undoBtn.classList.remove("is-holding");
    dom.undoFill.style.blockSize = "0%";
    dom.undoLabel.textContent = "Undo";
    dom.whisperLine.classList.remove("is-danger");

    if (!didReset) {
      performShortUndo();
    }
  }

  function performShortUndo() {
    cancelCommitAndWordTimers();
    if (state.currentPath.length > 0) {
      state.currentPath = state.currentPath.slice(0, -1);
      pulseHaptic(8);
      syncTreeVisuals();
      renderTape();
      if (state.currentPath.length > 0) {
        scheduleAutoCommit(0);
        setWhisper("Stepped back one branch.");
      } else {
        setWhisper("Back at the root hub.");
      }
    } else if (state.phraseTokens.length > 0) {
      state.phraseTokens.pop();
      synth.playCommitTick(false);
      pulseHaptic(10);
      renderTape();
      setWhisper(state.phraseTokens.length === 0 ? "Clean tape." : "Removed last stamp.");
    } else {
      setWhisper("Tape is already empty.");
    }
  }

  function resetPhrase() {
    stopPlayback();
    cancelCommitAndWordTimers();
    state.currentPath = "";
    state.phraseTokens = [];
    synth.playCommitTick(false);
    pulseHaptic(24);
    syncTreeVisuals();
    renderTape();
    showToast("Fresh paper tape loaded", "var(--brass)", 1900);
    setWhisper("Fresh paper tape loaded.");
  }

  function setWhisper(text, isDanger = false) {
    dom.whisperLine.textContent = text;
    dom.whisperLine.classList.toggle("is-danger", isDanger);
  }

  function triggerShake() {
    dom.treeCard.classList.remove("is-shaking");
    void dom.treeCard.offsetWidth;
    dom.treeCard.classList.add("is-shaking");
  }

  // -------------------------------------------------------------------------
  // 7. Station Demo & Full Phrase Playback
  // -------------------------------------------------------------------------
  function sleep(ms, signal) {
    return new Promise((resolve, reject) => {
      const id = setTimeout(resolve, ms);
      signal?.addEventListener("abort", () => {
        clearTimeout(id);
        reject(new DOMException("Aborted", "AbortError"));
      }, { once: true });
    });
  }

  function stopPlayback() {
    if (!state.isPlayingBack) return;
    state.playbackAbort?.abort();
    state.playbackAbort = null;
    state.isPlayingBack = false;
    state.playingTokenId = null;
    state.currentPath = "";
    synth.setTone(false);
    dom.pilotLamp.className = "pilot-lamp";
    setTimedKeycapHighlight(null);
    dom.iconPlay.hidden = false;
    dom.iconStop.hidden = true;
    syncTreeVisuals();
    renderTape();
  }

  async function demonstrateNode(node) {
    if (!node.raw) return;
    stopPlayback();
    cancelCommitAndWordTimers();

    const ctrl = new AbortController();
    state.playbackAbort = ctrl;
    state.isPlayingBack = true;
    state.currentPath = "";
    syncTreeVisuals();

    const label = node.char || toGlyphs(node.raw);
    showToast(`Tracing ${label}: ${toGlyphs(node.raw)}`, node.lastSym === "." ? "var(--dit)" : "var(--dah)", 2400);
    setWhisper(`Tracing ${label}: ${toGlyphs(node.raw)}`);

    try {
      const unit = ditMs();
      for (const sym of node.raw) {
        state.currentPath += sym;
        animateCourierSpark(state.currentPath, sym);
        syncTreeVisuals();

        setTimedKeycapHighlight(sym);
        dom.pilotLamp.className = "pilot-lamp " + (sym === "." ? "is-on-dit" : "is-on-dah");
        synth.setTone(true);
        await sleep((sym === "." ? 1 : 3) * unit, ctrl.signal);

        synth.setTone(false);
        dom.pilotLamp.className = "pilot-lamp";
        setTimedKeycapHighlight(null);
        await sleep(unit, ctrl.signal);
      }

      await sleep(550, ctrl.signal);
      state.currentPath = "";
      state.isPlayingBack = false;
      syncTreeVisuals();
      setWhisper(`Your turn — try tapping ${label}!`);
    } catch (_) {}
  }

  async function togglePhrasePlayback() {
    if (state.isPlayingBack) {
      stopPlayback();
      setWhisper("Playback stopped.");
      return;
    }
    if (state.phraseTokens.length === 0) return;

    cancelCommitAndWordTimers();
    const ctrl = new AbortController();
    state.playbackAbort = ctrl;
    state.isPlayingBack = true;
    state.currentPath = "";
    dom.iconPlay.hidden = true;
    dom.iconStop.hidden = false;
    setWhisper("Transmitting tape…");

    try {
      const unit = ditMs();
      const snapshot = [...state.phraseTokens];
      for (const token of snapshot) {
        state.playingTokenId = token.id;
        state.currentPath = "";
        syncTreeVisuals();
        renderTape();

        if (token.char === " ") {
          await sleep(unit * 4, ctrl.signal);
          continue;
        }

        for (const sym of token.code) {
          state.currentPath += sym;
          animateCourierSpark(state.currentPath, sym);
          syncTreeVisuals();

          setTimedKeycapHighlight(sym);
          dom.pilotLamp.className = "pilot-lamp " + (sym === "." ? "is-on-dit" : "is-on-dah");
          synth.setTone(true);
          await sleep((sym === "." ? 1 : 3) * unit, ctrl.signal);

          synth.setTone(false);
          dom.pilotLamp.className = "pilot-lamp";
          setTimedKeycapHighlight(null);
          await sleep(unit, ctrl.signal);
        }
        await sleep(unit * 2.4, ctrl.signal);
      }

      state.playingTokenId = null;
      state.currentPath = "";
      state.isPlayingBack = false;
      dom.iconPlay.hidden = false;
      dom.iconStop.hidden = true;
      syncTreeVisuals();
      renderTape();
      setWhisper("Transmission complete.");
    } catch (_) {}
  }

  // -------------------------------------------------------------------------
  // 8. Event Wiring (Touch / Pointer, Keyboard, Settings & Theme)
  // -------------------------------------------------------------------------
  function bindHoldButton(el, onDown, onUp) {
    let activePointerId = null;
    el.addEventListener("pointerdown", (e) => {
      if (e.button !== 0 && e.pointerType === "mouse") return;
      e.preventDefault();
      synth.unlock();
      activePointerId = e.pointerId;
      try { el.setPointerCapture(e.pointerId); } catch (_) {}
      onDown();
    });

    const finish = (e) => {
      if (activePointerId !== null && e.pointerId === activePointerId) {
        activePointerId = null;
        onUp();
      }
    };
    el.addEventListener("pointerup", finish);
    el.addEventListener("pointercancel", finish);
    el.addEventListener("contextmenu", (e) => e.preventDefault());
  }

  bindHoldButton(dom.paddleBtn, beginManualKey, endManualKey);
  bindHoldButton(dom.undoBtn, beginUndo, endUndo);

  dom.ditBtn.addEventListener("click", () => {
    synth.unlock();
    emitTimedSymbol(".");
  });

  dom.dahBtn.addEventListener("click", () => {
    synth.unlock();
    emitTimedSymbol("-");
  });

  dom.gapBtn.addEventListener("click", () => {
    synth.unlock();
    insertWordGap();
  });

  dom.digitsToggleBtn.addEventListener("click", () => {
    state.showDigits = !state.showDigits;
    dom.digitsToggleBtn.setAttribute("aria-pressed", String(state.showDigits));
    if (state.currentPath.length > maxDepth()) {
      state.currentPath = "";
    }
    rebuildTreeDOM();
    const total = state.nodes.filter((n) => n.char).length;
    showToast(
      state.showDigits ? `${total} stations ready (A–Z, 0–9)` : `${total} stations ready (A–Z)`,
      "var(--dah)",
      2000
    );
  });

  dom.muteBtn.addEventListener("click", () => {
    state.muted = !state.muted;
    synth.setMuted(state.muted);
    dom.muteBtn.setAttribute("aria-pressed", String(state.muted));
    dom.muteBtn.setAttribute("aria-label", state.muted ? "Unmute sidetone" : "Mute sidetone");
    dom.iconSoundOn.hidden = state.muted;
    dom.iconSoundOff.hidden = !state.muted;
  });

  dom.playPhraseBtn.addEventListener("click", () => {
    synth.unlock();
    togglePhrasePlayback();
  });

  dom.copyPhraseBtn.addEventListener("click", async () => {
    const text = state.phraseTokens.map((t) => t.char).join("").trim();
    if (!text) return;
    try {
      await navigator.clipboard.writeText(text);
      dom.iconCopy.hidden = true;
      dom.iconCopied.hidden = false;
      showToast("Copied phrase to clipboard", "var(--success)", 1600);
      setTimeout(() => {
        dom.iconCopy.hidden = false;
        dom.iconCopied.hidden = true;
      }, 1300);
    } catch (_) {}
  });

  dom.nextPromptBtn.addEventListener("click", () => {
    state.practiceIndex = (state.practiceIndex + 1) % PRACTICE_WORDS.length;
    renderPracticeBar();
  });

  dom.closePromptBtn.addEventListener("click", () => {
    state.practiceEnabled = false;
    dom.promptsCheck.checked = false;
    renderPracticeBar();
  });

  // Settings Dialog & Light/Dark/System Theme Override
  dom.settingsBtn.addEventListener("click", () => {
    dom.settingsDialog.showModal();
  });

  dom.settingsDialog.addEventListener("click", (e) => {
    if (e.target === dom.settingsDialog) {
      dom.settingsDialog.close();
    }
  });

  dom.wpmSlider.addEventListener("input", () => {
    state.wpm = Number(dom.wpmSlider.value);
    dom.wpmOutput.textContent = `${state.wpm} WPM`;
  });

  dom.toneSlider.addEventListener("input", () => {
    state.freq = Number(dom.toneSlider.value);
    dom.toneOutput.textContent = `${state.freq} Hz`;
    synth.setFrequency(state.freq);
  });

  dom.promptsCheck.addEventListener("change", () => {
    state.practiceEnabled = dom.promptsCheck.checked;
    renderPracticeBar();
  });

  const colorMeta = document.querySelector('meta[name="color-scheme"]');
  const themeRadios = document.querySelectorAll('input[name="themeChoice"]');

  function syncThemeRadios() {
    let stored = null;
    try { stored = localStorage.getItem("color-scheme"); } catch (_) {}
    const val = stored === "dark" || stored === "light" ? stored : "system";
    themeRadios.forEach((r) => { r.checked = r.value === val; });
  }

  themeRadios.forEach((radio) => {
    radio.addEventListener("change", () => {
      if (!radio.checked) return;
      if (radio.value === "system") {
        colorMeta.content = "light dark";
        try { localStorage.removeItem("color-scheme"); } catch (_) {}
      } else {
        colorMeta.content = radio.value;
        try { localStorage.setItem("color-scheme", radio.value); } catch (_) {}
      }
    });
  });

  window.addEventListener("storage", (e) => {
    if (e.key === "color-scheme") {
      colorMeta.content = e.newValue ?? "light dark";
      syncThemeRadios();
    }
  });

  // Physical Keyboard Support (for iPad keyboards & desktop browsers)
  window.addEventListener("keydown", (e) => {
    if (dom.settingsDialog.open) return;
    if (e.metaKey || e.ctrlKey || e.altKey) {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "p") {
        e.preventDefault();
        togglePhrasePlayback();
      }
      return;
    }

    if (e.code === "Space") {
      e.preventDefault();
      if (!e.repeat) beginManualKey();
    } else if (e.key === ".") {
      e.preventDefault();
      if (!e.repeat) emitTimedSymbol(".");
    } else if (e.key === "-" || e.key === "–") {
      e.preventDefault();
      if (!e.repeat) emitTimedSymbol("-");
    } else if (e.key === "Backspace" || e.key === "Delete") {
      e.preventDefault();
      if (!e.repeat) beginUndo();
    } else if (e.key === "Enter" || e.key === "/") {
      e.preventDefault();
      if (!e.repeat) insertWordGap();
    } else if (e.key === "Escape") {
      stopPlayback();
      if (state.currentPath) commitCurrentPath();
    }
  });

  window.addEventListener("keyup", (e) => {
    if (e.code === "Space") {
      e.preventDefault();
      endManualKey();
    } else if (e.key === "Backspace" || e.key === "Delete") {
      e.preventDefault();
      endUndo();
    }
  });

  // -------------------------------------------------------------------------
  // 9. Boot
  // -------------------------------------------------------------------------
  syncThemeRadios();
  rebuildTreeDOM();
  renderTape();
  showToast("26 stations ready · tap any letter to trace", "var(--brass)", 3200);
})();
