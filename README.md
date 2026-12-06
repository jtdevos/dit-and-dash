# dit & dash `· —`

an unhurried macos desk toy for tapping 1844 wire protocol down a transit-map binary tree.

```text
                    ╭─── ( ○ ) ───╮
                 ·  │             │  —
            ╭───────╯             ╰───────╮
          ( E )                         ( T )
        ╭───┴───╮                     ╭───┴───╮
      · │       │ —                 · │       │ —
      ( I )   ( A )                 ( N )   ( M )
```

---

### premise

samuel morse and alfred vail more or less eyeballed huffman coding a century early by counting lead type in a morristown print shop: `E` gets a single dot, `T` gets a single dash, and `Q` requires a small expedition.

most morse trainers hand you flashcards and a stopwatch. **dit & dash** treats the alphabet like a mid-century municipal bus map instead. start at the hub; go left (`·`, pastel red) or right (`—`, pastel blue). with every press, half the remaining stations quietly dim out until only your letter is left standing, then stamps itself onto a strip of paper tape.

useful, probably. serious, no.

---

### the desk

| input | what happens |
| :--- | :--- |
| **`space`** *(hold)* or **paddle** | manual telegraph key — includes a live threshold gauge so you can watch a dot become a dash in real time |
| **`.`** *(period)* | emits a properly timed **dit** (`1` unit) and takes the left branch |
| **`-`** *(hyphen)* | emits a properly timed **dah** (`3` units) and takes the right branch |
| **`⌫`** *(tap)* | steps one station back up the tree, or pulls the last stamp off the tape |
| **`⌫`** *(long press)* | fills a small reset ring and loads fresh tape |
| **`↵`** *(return)* | commits the current letter early or drops in a word gap |
| **click any station** | plays its morse sequence and traces a courier dot down the route |
| **`⌘P`** / **`⌘T`** / **`⌘M`** | play back the whole tape / flip dark & light stock / mute the oscillator |

---

### small batch details

- **zero dependencies.** pure swift 6, swiftui `Canvas`, and `AVAudioEngine` on apple silicon. no electron, no analytics, no cloud sync for your dots.
- **click-free sidetone.** real-time 620 hz sine oscillator with a touch of second harmonic and a 6 ms envelope ramp, because life is too short for zero-crossing audio pops.
- **cartography.** orthogonal rounded-elbow transit routing with map casing, optional fifth-level commuter extension for digits `0–9`, and transient status toasts that stay out of the way.
- **whimsy, rationed.** optional word prompts if you want warm-ups, dry whispers in the margin if you tap `SOS` or `CQ`, and silence when you don't.

---

### running locally

requires macos 14+ and swift 6 (xcode 16+ command line tools).

```bash
# run directly from swiftpm
swift run

# or mint a standalone signed .app bundle into ./dist/MorseTree.app
./build-app.sh
open dist/MorseTree.app

# run the test suite
swift test
```

---

### colophon

set in rounded system type on flat slate & warm alabaster stock.  
released under the [mit license](./LICENSE). `— · —`
