import { readFileSync, writeFileSync } from "node:fs";

const flutterOutput = new URL("../assets/puzzles.json", import.meta.url);
const kotlinOutput = new URL("../app/src/main/java/dev/sudoku/offline/PuzzleCatalog.kt", import.meta.url);
const legacyPuzzles = {
    "puzzle-001": "000806930070090004000504086095040268000380479047960013162437800030020007700609000",
    "puzzle-002": "800152067705304000003000048150200900902000410000901025301820050609500000070009632",
    "puzzle-003": "700056020000824109020001805000080006060209050080615200809060000502703600070000032",
};
const cells = Array.from({ length: 81 }, (_, cell) => cell);
const units = Array.from({ length: 9 }, (_, index) => [
    cells.filter((cell) => Math.floor(cell / 9) === index),
    cells.filter((cell) => cell % 9 === index),
    cells.filter((cell) => Math.floor(cell / 27) * 3 + Math.floor((cell % 9) / 3) === index),
]).flat();
const peers = cells.map((cell) =>
    [...new Set(units.filter((unit) => unit.includes(cell)).flat())].filter((peer) => peer !== cell),
);
const digitMasks = Array.from({ length: 9 }, (_, index) => 1 << index);
const allDigits = 511;
const digit = (mask) => 32 - Math.clz32(mask);
const oneDigit = (mask) => mask !== 0 && (mask & (mask - 1)) === 0;
const options = (grid, cell) => peers[cell].reduce(
    (mask, peer) => grid[peer] === 0 ? mask : mask & ~digitMasks[grid[peer] - 1],
    allDigits,
);

let seed = 0xa643d03b;
function randomIndex(maximum) {
    seed ^= seed << 13;
    seed ^= seed >>> 17;
    seed ^= seed << 5;
    return (seed >>> 0) % maximum;
}

function shuffled(values) {
    const result = [...values];
    for (let index = result.length - 1; index > 0; index--) {
        const other = randomIndex(index + 1);
        [result[index], result[other]] = [result[other], result[index]];
    }
    return result;
}

function solutions(grid, limit, randomize = false) {
    const found = [];
    function search() {
        let nextCell = -1;
        let nextDigits;
        for (const cell of cells) {
            if (grid[cell] !== 0) continue;
            const mask = options(grid, cell);
            const possible = digitMasks.filter((bit) => mask & bit);
            if (possible.length === 0) return;
            if (nextCell < 0 || possible.length < nextDigits.length) {
                nextCell = cell;
                nextDigits = possible;
            }
        }
        if (nextCell < 0) {
            found.push([...grid]);
            return;
        }
        for (const bit of randomize ? shuffled(nextDigits) : nextDigits) {
            grid[nextCell] = digit(bit);
            search();
            if (found.length === limit) break;
        }
        grid[nextCell] = 0;
    }
    search();
    return found;
}

function hiddenSingle(candidates) {
    for (const unit of units) {
        for (const bit of digitMasks) {
            const matches = unit.filter((cell) => candidates[cell] & bit);
            if (matches.length === 1) return [matches[0], bit];
        }
    }
    return null;
}

function eliminateLockedCandidate(candidates) {
    for (const source of units) {
        for (const bit of digitMasks) {
            const matches = source.filter((cell) => candidates[cell] & bit);
            if (matches.length < 2 || matches.length > 3) continue;
            for (const destination of units) {
                if (destination === source || !matches.every((cell) => destination.includes(cell))) continue;
                const removals = destination.filter((cell) => !source.includes(cell) && candidates[cell] & bit);
                if (removals.length === 0) continue;
                removals.forEach((cell) => { candidates[cell] &= ~bit; });
                return true;
            }
        }
    }
    return false;
}

function eliminateNakedPair(candidates) {
    for (const unit of units) {
        for (const cell of unit) {
            const bits = candidates[cell];
            if (digitMasks.filter((bit) => bits & bit).length !== 2) continue;
            const pair = unit.filter((other) => candidates[other] === bits);
            if (pair.length !== 2) continue;
            const removals = unit.filter((other) => !pair.includes(other) && candidates[other] & bits);
            if (removals.length === 0) continue;
            removals.forEach((other) => { candidates[other] &= ~bits; });
            return true;
        }
    }
    return false;
}

function difficulty(grid) {
    const board = [...grid];
    const candidates = grid.map((value, cell) => value === 0 ? options(grid, cell) : 0);
    let hardest = "EASY";
    while (board.includes(0)) {
        if (board.some((value, cell) => value === 0 && candidates[cell] === 0)) return null;
        const singleCell = candidates.findIndex(oneDigit);
        let placement = singleCell < 0 ? null : [singleCell, candidates[singleCell]];
        if (!placement) {
            placement = hiddenSingle(candidates);
            if (placement && hardest === "EASY") hardest = "MEDIUM";
        }
        if (placement) {
            const [cell, bit] = placement;
            board[cell] = digit(bit);
            candidates[cell] = 0;
            peers[cell].forEach((peer) => { candidates[peer] &= ~bit; });
        } else if (eliminateLockedCandidate(candidates) || eliminateNakedPair(candidates)) {
            hardest = "HARD";
        } else {
            return null;
        }
    }
    const valid = units.every((unit) => new Set(unit.map((cell) => board[cell])).size === 9);
    return valid ? hardest : null;
}

const target = 100;
const catalog = { EASY: new Set(), MEDIUM: new Set(), HARD: new Set() };
for (let attempt = 0; Object.values(catalog).some((puzzles) => puzzles.size < target); attempt++) {
    if (attempt === 5000) throw new Error("Could not fill the catalog");
    const [grid] = solutions(Array(81).fill(0), 1, true);
    let clues = 81;
    const found = new Map();
    for (const cell of shuffled(cells)) {
        const prior = grid[cell];
        grid[cell] = 0;
        if (solutions(grid, 2).length !== 1) {
            grid[cell] = prior;
            continue;
        }
        clues--;
        if (clues > 35) continue;
        const level = difficulty(grid);
        if (level !== null && catalog[level].size < target) found.set(level, grid.join(""));
    }
    for (const [level, puzzle] of found) catalog[level].add(puzzle);
}

const lines = [
    "package dev.sudoku.offline",
    "",
    "// Generated by tools/generate-puzzles.mjs.",
    "internal val puzzleCatalog = mapOf(",
    ...Object.entries(catalog).flatMap(([level, puzzles]) => [
        `    SudokuDifficulty.${level} to listOf(`,
        ...[...puzzles].map((puzzle) => `        "${puzzle}",`),
        "    ),",
    ]),
    ")",
    "",
];
const flutterCatalog = {
    ...legacyPuzzles,
    ...Object.fromEntries(Object.entries(catalog).flatMap(([level, puzzles]) =>
        [...puzzles].map((puzzle, index) =>
            [`${level.toLowerCase()}-${String(index + 1).padStart(3, "0")}`, puzzle],
        ),
    )),
};
const flutterContent = `${JSON.stringify(flutterCatalog, null, 2)}\n`;
const kotlinContent = lines.join("\n");

if (process.argv.includes("--check")) {
    if (readFileSync(flutterOutput, "utf8").replaceAll("\r\n", "\n") !== flutterContent) {
        throw new Error("Flutter catalog differs from the validated generator output");
    }
    if (readFileSync(kotlinOutput, "utf8").replaceAll("\r\n", "\n") !== kotlinContent) {
        throw new Error("Kotlin baseline differs from the validated generator output");
    }
    console.log("Verified 303 Flutter puzzles and 300 Kotlin baseline puzzles");
} else {
    writeFileSync(flutterOutput, flutterContent, "utf8");
}
