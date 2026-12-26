const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

function load(name) {
    const ctx = {};
    vm.runInNewContext(fs.readFileSync(path.join(__dirname, "../MacShell", name), "utf8").replace(".pragma library", ""), ctx);
    return ctx;
}
const list = load("EmojiData.js").list, he = load("EmojiHebrew.js");
// the search function itself, taken from MacBar.qml
const qml = fs.readFileSync(path.join(__dirname, "../MacShell/MacBar.qml"), "utf8");
const from = qml.indexOf("    function emojiItems(q, cat)"), src = qml.slice(from, qml.indexOf("    function emojiPick(en)", from));
const emojiItems = vm.runInNewContext("(" + src.trim() + ")", { root: { emojiList: list }, EmojiHebrew: he, emojiRecent: [], emojiIndex: {} });
const find = (q) => Array.from(emojiItems(q, 0), (e) => e[0]);

test("Hebrew names come first", () => {
    assert.equal(find("אש")[0], "🔥");
    assert.equal(find("פיצה")[0], "🍕");
    assert.equal(find("לב אדום")[0], "❤️");
});
test("Hebrew keywords, prefixes and flags", () => {
    assert.ok(find("חחח").includes("😂"));
    assert.ok(find("כלב").includes("🐶"));
    assert.ok(find("להבות").includes("❤️‍🔥"));       // "לב בלהבות"
    assert.ok(find("ישראל").includes("🇮🇱"));
    assert.ok(find("דגל ישראל").includes("🇮🇱"));
});
test("the middle of a word does not match", () => assert.ok(!find("אש").includes("🗣️")));       // "ראש"
test("Hebrew punctuation is accepted in both forms", () => {
    assert.ok(find("עב״מ").length > 0);
    assert.deepEqual(find("עב״מ"), find('עב"מ'));
});
test("special characters are plain text", () => assert.deepEqual(find("אש("), []));
test("English search still works", () => assert.equal(find("pizza")[0], "🍕"));
test("every emoji has Hebrew words", () => {
    assert.equal(list.filter((e) => he.words[e[0].replace(/\uFE0F/g, "")] === undefined).map((e) => e[1]).join(", "), "");
});
