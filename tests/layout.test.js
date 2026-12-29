// Checks the window placement against positions measured in GNOME Shell 51.2 at 2560x1440.
// Run: node tests/layout.test.js
const fs = require("fs");
const path = require("path");
const source = fs.readFileSync(path.join(__dirname, "../package/contents/ui/app/layout.js"), "utf8").replace(".pragma library", "");
const {place} = new Function(source + "; return {place};")();

const calc = {key: "calc", x: 1100, y: 428, width: 360, height: 616};
const text = {key: "text", x: 930, y: 476, width: 700, height: 520};
const files = {key: "files", x: 835, y: 461, width: 890, height: 550};
const work = {width: 2560, height: 1408};

const cases = [
    // card position and size, then what GNOME showed (screen coordinates)
    [[calc, text, files], [192, 104, 2175, 1196], {calc: [212, 409, 342, 585], text: [656, 455, 665, 494], files: [1462, 440, 846, 523]}],
    [[text, files], [266, 185.4, 2028, 1115], {text: [947, 210.4, 665, 494], files: [857, 758.4, 846, 523]}],
];
let failed = 0;
for (const [windows, [x, y, width, height], expected] of cases) {
    const slots = place(windows, work, {width, height}, 1440, 32);
    for (const key in expected) {
        const got = [slots[key].x + x, slots[key].y + y, slots[key].width, slots[key].height];
        const off = Math.max(...got.map((v, i) => Math.abs(v - expected[key][i])));
        if (off > 2) {
            failed++;
        }
        console.log(off > 2 ? "FAIL" : "ok  ", key, got.map(v => Math.round(v)).join(","), "GNOME", expected[key].join(","));
    }
}
process.exit(failed ? 1 : 0);
