.pragma library

// ═══════════════════════════════════════════════════════════════════════════
//  osk.js - the on-screen keyboard's keys: English (US), 15 units wide, five
//  rows. The shell's keyboard (services/Osk.qml, modules/OnScreenKeyboard.qml)
//  and the lock screen's (modules/LockView.qml) both use it, drawn by
//  components/OskKeys.qml; the login screen has a copy
//  (extras/frameshell-sddm/components/osk.js - keep the two the same).
//
//  Esc is in the top-left corner (where ` ~ used to be); the bottom row starts
//  Ctrl, Super, Alt.
//
//  A key:
//    k       its xkb key name (Hyprland finds it on the keyboard layout)
//    l / s   its label, and with Shift
//    kind    "char" (types something), "key" (Esc, Enter, the arrows, Space ...),
//            "shift", "caps", "ctrl", "alt", "super", "hide"
//    letter  a letter: Caps makes it a capital
//    icon    drawn instead of a label (OskKeys.qml's KeyIcon)
//    w       its width in units (1 = a letter)
// ═══════════════════════════════════════════════════════════════════════════

var unitsWide = 15;

function chars(list) {
    return list.map(function (c) {
        return { k: c[0], l: c[1], s: c[2], kind: "char", letter: false, w: 1 };
    });
}

function letters(str) {
    return str.split("").map(function (c) {
        return { k: c, l: c, s: c.toUpperCase(), kind: "char", letter: true, w: 1 };
    });
}

function key(k, w, extra) {
    return Object.assign({ k: k, l: "", s: "", kind: "key", letter: false, w: w }, extra || {});
}

var rows = [
    // Esc  1 2 3 4 5 6 7 8 9 0 - =  Backspace
    [key("Escape", 1, { l: "Esc", s: "Esc" })].concat(
        chars([["1", "1", "!"], ["2", "2", "@"], ["3", "3", "#"], ["4", "4", "$"], ["5", "5", "%"],
               ["6", "6", "^"], ["7", "7", "&"], ["8", "8", "*"], ["9", "9", "("], ["0", "0", ")"],
               ["minus", "-", "_"], ["equal", "=", "+"]]),
        [key("BackSpace", 2, { icon: "backspace" })]),
    // Tab  q w e r t y u i o p [ ]  \
    [key("Tab", 1.5, { icon: "tab" })].concat(
        letters("qwertyuiop"),
        chars([["bracketleft", "[", "{"], ["bracketright", "]", "}"]]),
        [Object.assign(chars([["backslash", "\\", "|"]])[0], { w: 1.5 })]),
    // Caps  a s d f g h j k l ; '  Enter
    [key("", 1.75, { kind: "caps", icon: "caps" })].concat(
        letters("asdfghjkl"),
        chars([["semicolon", ";", ":"], ["apostrophe", "'", "\""]]),
        [key("Return", 2.25, { icon: "enter" })]),
    // Shift  z x c v b n m , . /  Up  Shift
    [key("", 2.5, { kind: "shift", icon: "shift" })].concat(
        letters("zxcvbnm"),
        chars([["comma", ",", "<"], ["period", ".", ">"], ["slash", "/", "?"]]),
        [key("Up", 1.25, { icon: "up" }), key("", 1.25, { kind: "shift", icon: "shift" })]),
    // Ctrl  Super  Alt  Space  hide  Left  Down  Right
    [key("", 1.25, { kind: "ctrl", l: "Ctrl", s: "Ctrl" }),
     key("", 1.25, { kind: "super", l: "Super", s: "Super" }),
     key("", 1.25, { kind: "alt", l: "Alt", s: "Alt" }),
     key("space", 6.25),
     key("", 1.25, { kind: "hide", icon: "hide" }),
     key("Left", 1.25, { icon: "left" }),
     key("Down", 1.25, { icon: "down" }),
     key("Right", 1.25, { icon: "right" })]
];

// every key with its place: {key, row, x (units)}
var keys = (function () {
    var out = [];
    for (var r = 0; r < rows.length; r++) {
        var x = 0;
        for (var i = 0; i < rows[r].length; i++) {
            out.push({ key: rows[r][i], row: r, x: x });
            x += rows[r][i].w;
        }
    }
    return out;
})();

// what a key types into a text field: a "char" with Shift (a letter in capitals with
// Caps or Shift, not both), a space for Space; "" for any other key
function text(k, shift, caps) {
    if (k.k === "space")
        return " ";
    if (k.kind !== "char")
        return "";
    return (k.letter ? caps !== shift : shift) ? k.s : k.l;
}

// what a key shows
function label(k, shift, caps) {
    return k.kind === "char" ? text(k, shift, caps) : k.l;
}
