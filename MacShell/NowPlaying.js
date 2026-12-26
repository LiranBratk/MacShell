.pragma library
// Which media player the shell shows. The same file is in MacShell/ and MacLock/ (two separate configs).

function isSpotify(p) { return String(p.dbusName || "").indexOf("org.mpris.MediaPlayer2.spotify") === 0; }

// Spotify with a song (playing or paused) > a player that plays > a paused one with a song > any player.
// The song matters: Chromium browsers register an empty player that is there even when no tab plays anything, and
// showing it instead of the player just paused left no way to resume.
function pick(players) {
    function rank(p) {
        var song = (p.trackTitle || "") !== "";
        return isSpotify(p) && song ? 3 : p.isPlaying ? 2 : song ? 1 : 0;
    }
    var best = null;
    for (var i = 0; i < players.length; i++)
        if (!best || rank(players[i]) > rank(best)) best = players[i];
    return best;
}
