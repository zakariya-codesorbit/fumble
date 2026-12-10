"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.AI_PROMPT_MEANINGLESS_MESSAGE = exports.AI_PROMPT_TOO_SHORT_MESSAGE = exports.AI_PROMPT_MIN_LETTERS = exports.AI_PROMPT_MIN_CHARS = void 0;
exports.validateAiPrompt = validateAiPrompt;
exports.assertMeaningfulAiPrompt = assertMeaningfulAiPrompt;
const https_1 = require("firebase-functions/v2/https");
/** Keep in sync with Flutter `lib/utils/ai_prompt_validator.dart`. */
exports.AI_PROMPT_MIN_CHARS = 8;
exports.AI_PROMPT_MIN_LETTERS = 5;
exports.AI_PROMPT_TOO_SHORT_MESSAGE = "Record a memory before generating.";
exports.AI_PROMPT_MEANINGLESS_MESSAGE = "Enter a clear description with real words before generating. Random letters or numbers will not work.";
const KEYBOARD_ROWS = [
    "qwertyuiop",
    "poiuytrewq",
    "asdfghjkl",
    "lkjhgfdsa",
    "zxcvbnm",
    "mnbvcxz",
    "1234567890",
    "0987654321",
];
const NEIGHBORS = {
    q: "wa",
    w: "qeas",
    e: "wrds",
    r: "etdf",
    t: "ryfg",
    y: "tugh",
    u: "yihj",
    i: "uokj",
    o: "iplk",
    p: "ol",
    a: "qwsz",
    s: "awedxz",
    d: "serfcx",
    f: "drtgvc",
    g: "ftyhbv",
    h: "gyujnb",
    j: "huiknm",
    k: "jiolm",
    l: "kop",
    z: "asx",
    x: "zsdc",
    c: "xdfv",
    v: "cfgb",
    b: "vghn",
    n: "bhjm",
    m: "njk",
};
function validateAiPrompt(raw, minChars = exports.AI_PROMPT_MIN_CHARS) {
    const text = String(raw ?? "").trim();
    if (text.length < minChars)
        return "too_short";
    const letters = (text.match(/[A-Za-z]/g) ?? []).length;
    if (letters < exports.AI_PROMPT_MIN_LETTERS)
        return "meaningless";
    const alphaNums = (text.match(/[A-Za-z0-9]/g) ?? []).length;
    if (alphaNums === 0)
        return "meaningless";
    const digits = (text.match(/\d/g) ?? []).length;
    if (digits / alphaNums >= 0.35)
        return "meaningless";
    if (/(.)\1{3,}/i.test(text))
        return "meaningless";
    const compact = text.toLowerCase().replace(/[^a-z0-9]/g, "");
    if (compact.length >= 6 && isKeyboardWalk(compact))
        return "meaningless";
    const tokens = text
        .split(/[^A-Za-z0-9]+/)
        .map((t) => t.trim())
        .filter(Boolean);
    if (tokens.length === 0)
        return "meaningless";
    let mashedTokens = 0;
    let letterTokens = 0;
    for (const token of tokens) {
        const letterCount = (token.match(/[A-Za-z]/g) ?? []).length;
        if (letterCount < 3)
            continue;
        letterTokens++;
        if (isMashedToken(token))
            mashedTokens++;
    }
    if (letterTokens > 0 && mashedTokens / letterTokens >= 0.6) {
        return "meaningless";
    }
    if (!/\s/.test(text) &&
        (isMashedToken(compact) || (digits > 0 && compact.length >= 10))) {
        return "meaningless";
    }
    const vowels = (text.match(/[aeiouy]/gi) ?? []).length;
    if (letters >= 8 && vowels / letters < 0.18)
        return "meaningless";
    return null;
}
/** Throws before any credit debit when the prompt/memory is unusable. */
function assertMeaningfulAiPrompt(raw, opts) {
    const text = String(raw ?? "").trim();
    const issue = validateAiPrompt(text, opts?.minChars ?? exports.AI_PROMPT_MIN_CHARS);
    if (issue === "too_short") {
        throw new https_1.HttpsError("failed-precondition", opts?.tooShortMessage ?? exports.AI_PROMPT_TOO_SHORT_MESSAGE);
    }
    if (issue === "meaningless") {
        throw new https_1.HttpsError("failed-precondition", opts?.meaninglessMessage ?? exports.AI_PROMPT_MEANINGLESS_MESSAGE);
    }
    return text;
}
function isMashedToken(token) {
    const lower = token.toLowerCase();
    const lettersOnly = lower.replace(/[^a-z]/g, "");
    if (lettersOnly.length < 4)
        return false;
    if (isKeyboardWalk(lower) || isKeyboardWalk(lettersOnly))
        return true;
    const vowels = (lettersOnly.match(/[aeiouy]/g) ?? []).length;
    if (vowels / lettersOnly.length < 0.15)
        return true;
    if (/[bcdfghjklmnpqrstvwxz]{5,}/i.test(lettersOnly))
        return true;
    const unique = new Set(lettersOnly.split("")).size;
    if (lettersOnly.length >= 8 && unique / lettersOnly.length < 0.35) {
        return true;
    }
    return false;
}
function isKeyboardWalk(value) {
    if (value.length < 4)
        return false;
    for (const row of KEYBOARD_ROWS) {
        for (let i = 0; i <= value.length - 4; i++) {
            if (row.includes(value.slice(i, i + 4)))
                return true;
        }
    }
    let adjacent = 0;
    let pairs = 0;
    for (let i = 0; i < value.length - 1; i++) {
        const a = value[i];
        const b = value[i + 1];
        if (!/[a-z]/i.test(a) || !/[a-z]/i.test(b))
            continue;
        pairs++;
        const n = NEIGHBORS[a.toLowerCase()];
        if (n?.includes(b.toLowerCase()))
            adjacent++;
    }
    return pairs >= 3 && adjacent / pairs >= 0.7;
}
//# sourceMappingURL=aiPromptValidation.js.map