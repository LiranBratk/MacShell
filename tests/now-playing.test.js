const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const read = (dir) => fs.readFileSync(path.join(__dirname, "..", dir, "NowPlaying.js"), "utf8");
const ctx = {};
vm.runInNewContext(read("MacShell").replace(".pragma library", ""), ctx);
const player = (name, trackTitle, isPlaying) => ({ dbusName: "org.mpris.MediaPlayer2." + name, trackTitle, isPlaying });
const picked = (...ps) => { const p = ctx.pick(ps); return p && p.dbusName.slice("org.mpris.MediaPlayer2.".length); };

const idleBrave = player("brave.instance1", "", false);

test("a paused song stays, even next to a browser's empty player", () => {
    assert.equal(picked(idleBrave, player("spotify", "Song", false)), "spotify");
    assert.equal(picked(idleBrave, player("mpv", "Film", false)), "mpv");
});
test("Spotify wins over everything else, playing or paused", () => {
    const video = player("brave.instance1", "Video", true);
    assert.equal(picked(video, player("spotify", "Song", true)), "spotify");
    assert.equal(picked(video, player("spotify", "Song", false)), "spotify");
});
test("without a song in Spotify, the player that plays is shown", () => {
    assert.equal(picked(player("spotify", "", false), player("mpv", "Film", true)), "mpv");
    assert.equal(picked(player("vlc", "Paused", false), player("mpv", "Film", true)), "mpv");
});
test("no players", () => assert.equal(picked(), null));
test("MacShell and MacLock have the same copy", () => assert.equal(read("MacShell"), read("MacLock")));
