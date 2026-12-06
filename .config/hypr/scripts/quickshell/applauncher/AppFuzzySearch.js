.pragma library

/**
 * Neovim / fzf-style Fuzzy Search Engine for App Launcher
 * - Optimal DP subsequence alignment (matches acronyms like "vsc" -> "Visual Studio Code")
 * - Word-boundary, camelCase, consecutive-run, and start-of-string bonuses
 * - Space-separated multi-token queries (all tokens must match)
 * - Multi-field scoring across Name, Binary, GenericName, Keywords, and Comment
 * - RichText HTML character highlight generator
 */

var NEG_INF = -1e9;

function isSeparator(ch) {
    return ch === " " || ch === "-" || ch === "_" || ch === "." || ch === "/" || ch === ":";
}

function charBonus(text, tLower, idx) {
    if (idx === 0) return 32;
    let prev = text[idx - 1];
    if (isSeparator(prev)) return 26;
    // camelCase boundary (lowercase followed by uppercase)
    if (text[idx] !== tLower[idx] && prev === prev.toLowerCase() && prev !== prev.toUpperCase()) {
        return 22;
    }
    return 0;
}

/**
 * Optimal subsequence fuzzy match using DP (fzy / fzf-style)
 * Returns { matched, score, indices }
 */
function fuzzyMatchToken(pattern, text) {
    if (!pattern || pattern.length === 0) {
        return { matched: true, score: 0, indices: [] };
    }
    if (!text || text.length === 0) {
        return { matched: false, score: -1, indices: [] };
    }

    let pLen = pattern.length;
    let tLen = text.length;
    if (pLen > tLen) {
        return { matched: false, score: -1, indices: [] };
    }

    let pLower = pattern.toLowerCase();
    let tLower = text.toLowerCase();

    // Fast subsequence pre-check
    let scanP = 0;
    for (let i = 0; i < tLen && scanP < pLen; i++) {
        if (tLower[i] === pLower[scanP]) scanP++;
    }
    if (scanP < pLen) {
        return { matched: false, score: -1, indices: [] };
    }

    // Exact full-string match
    if (tLower === pLower) {
        let allIdx = [];
        for (let i = 0; i < tLen; i++) allIdx.push(i);
        return { matched: true, score: 2000, indices: allIdx };
    }

    // Exact prefix match
    if (tLower.indexOf(pLower) === 0) {
        let prefIdx = [];
        for (let i = 0; i < pLen; i++) prefIdx.push(i);
        return { matched: true, score: 1500 - (tLen - pLen), indices: prefIdx };
    }

    // DP tables:
    // D[i][j] = best score matching pattern[0..i] ending exactly at text[j]
    // M[i][j] = best score matching pattern[0..i] within text[0..j]
    let bonuses = new Array(tLen);
    for (let j = 0; j < tLen; j++) {
        bonuses[j] = charBonus(text, tLower, j);
    }

    let D = new Array(pLen);
    let M = new Array(pLen);
    for (let i = 0; i < pLen; i++) {
        D[i] = new Array(tLen);
        M[i] = new Array(tLen);
    }

    for (let i = 0; i < pLen; i++) {
        let pCh = pLower[i];
        let prevBest = NEG_INF;

        for (let j = 0; j < tLen; j++) {
            let diag = NEG_INF;
            if (tLower[j] === pCh) {
                if (i === 0) {
                    // Slight penalty for starting later in the string
                    diag = 16 + bonuses[j] - (j * 1.5);
                } else if (j > 0) {
                    let fromConsec = D[i - 1][j - 1] > NEG_INF / 2
                        ? D[i - 1][j - 1] + 24 + bonuses[j] * 0.5
                        : NEG_INF;
                    let fromGap = M[i - 1][j - 1] > NEG_INF / 2
                        ? M[i - 1][j - 1] + 12 + bonuses[j] - 3
                        : NEG_INF;
                    diag = fromConsec > fromGap ? fromConsec : fromGap;
                }
            }
            D[i][j] = diag;
            let gapPen = (j > 0 && prevBest > NEG_INF / 2) ? (prevBest - 1) : NEG_INF;
            prevBest = diag > gapPen ? diag : gapPen;
            M[i][j] = prevBest;
        }
    }

    // Find best ending column for last pattern char
    let bestScore = NEG_INF;
    let bestEnd = -1;
    for (let j = pLen - 1; j < tLen; j++) {
        if (D[pLen - 1][j] > bestScore) {
            bestScore = D[pLen - 1][j];
            bestEnd = j;
        }
    }

    if (bestEnd === -1 || bestScore <= NEG_INF / 2) {
        return { matched: false, score: -1, indices: [] };
    }

    // Backtrack to recover optimal matched indices
    let indices = new Array(pLen);
    let curJ = bestEnd;
    for (let i = pLen - 1; i >= 0; i--) {
        indices[i] = curJ;
        if (i === 0) break;

        let targetScore = D[i][curJ];
        let b = bonuses[curJ];
        // Check if we came from a consecutive match
        if (curJ > 0 && D[i - 1][curJ - 1] > NEG_INF / 2 &&
            Math.abs((D[i - 1][curJ - 1] + 24 + b * 0.5) - targetScore) < 0.001) {
            curJ = curJ - 1;
        } else {
            // Find the best previous match j < curJ
            let bestPrevJ = curJ - 1;
            let bestPrevVal = NEG_INF;
            for (let k = curJ - 1; k >= i - 1; k--) {
                if (D[i - 1][k] > NEG_INF / 2) {
                    let cand = D[i - 1][k] - (curJ - 1 - k);
                    if (cand > bestPrevVal) {
                        bestPrevVal = cand;
                        bestPrevJ = k;
                    }
                }
            }
            curJ = bestPrevJ;
        }
    }

    // Bonus for compact span and shorter total string
    let span = indices[pLen - 1] - indices[0] + 1;
    let finalScore = bestScore - (span - pLen) * 1.5 - (tLen * 0.25);

    // Extra boost if it's a contiguous substring match
    if (span === pLen) {
        finalScore += 180;
    }

    return { matched: true, score: finalScore, indices: indices };
}

/**
 * Multi-token fuzzy matcher (space-separated tokens, all must match)
 */
function fuzzyMatchMulti(tokens, text) {
    if (!tokens || tokens.length === 0) {
        return { matched: true, score: 0, indices: [] };
    }
    if (!text || text.length === 0) {
        return { matched: false, score: -1, indices: [] };
    }

    let totalScore = 0;
    let indexMap = {};

    for (let i = 0; i < tokens.length; i++) {
        let res = fuzzyMatchToken(tokens[i], text);
        if (!res.matched) {
            return { matched: false, score: -1, indices: [] };
        }
        totalScore += res.score;
        for (let k = 0; k < res.indices.length; k++) {
            indexMap[res.indices[k]] = true;
        }
    }

    let merged = [];
    for (let key in indexMap) {
        merged.push(parseInt(key, 10));
    }
    merged.sort(function(a, b) { return a - b; });

    return { matched: true, score: totalScore, indices: merged };
}

/**
 * Score an app object across Name, Binary, GenericName, Keywords, and Comment.
 * Supports multi-token queries where tokens can match across different fields.
 */
function scoreApp(query, app) {
    let trimmed = query ? query.trim() : "";
    if (trimmed.length === 0) {
        return { matched: true, score: 0, nameIndices: [], subIndices: [] };
    }

    let tokens = trimmed.split(/\s+/).filter(function(t) { return t.length > 0; });
    let name = app.name || "";
    let binary = app.binary || "";
    let generic = app.genericName || "";
    let keywords = app.keywords || "";
    let comment = app.comment || "";
    let subText = generic || binary || "";

    // Fast path: all tokens match primary name
    let nameAll = fuzzyMatchMulti(tokens, name);
    let bestScore = nameAll.matched ? (nameAll.score * 3.0 + 400) : NEG_INF;
    let nameIndices = nameAll.matched ? nameAll.indices : [];
    let subIndices = [];

    // Also score each token independently across all fields (like fzf / Telescope)
    let crossScore = 0;
    let crossMatched = true;
    let crossNameMap = {};
    let crossSubMap = {};

    for (let i = 0; i < tokens.length; i++) {
        let tok = tokens[i];
        let mName = fuzzyMatchToken(tok, name);
        let mBin = fuzzyMatchToken(tok, binary);
        let mGen = fuzzyMatchToken(tok, generic);
        let mKey = fuzzyMatchToken(tok, keywords);
        let mCom = fuzzyMatchToken(tok, comment);

        let tokBest = NEG_INF;
        if (mName.matched) {
            let s = mName.score * 3.0;
            if (s > tokBest) tokBest = s;
            for (let k = 0; k < mName.indices.length; k++) crossNameMap[mName.indices[k]] = true;
        }
        if (mBin.matched) {
            let s = mBin.score * 2.2;
            if (s > tokBest) tokBest = s;
            if (!generic && mBin.indices.length > 0) {
                for (let k = 0; k < mBin.indices.length; k++) crossSubMap[mBin.indices[k]] = true;
            }
        }
        if (mGen.matched) {
            let s = mGen.score * 1.7;
            if (s > tokBest) tokBest = s;
            for (let k = 0; k < mGen.indices.length; k++) crossSubMap[mGen.indices[k]] = true;
        }
        if (mKey.matched) {
            let s = mKey.score * 1.1;
            if (s > tokBest) tokBest = s;
        }
        if (mCom.matched) {
            let s = mCom.score * 0.85;
            if (s > tokBest) tokBest = s;
        }

        if (tokBest <= NEG_INF / 2) {
            crossMatched = false;
            break;
        }
        crossScore += tokBest;
    }

    if (!nameAll.matched && !crossMatched) {
        return { matched: false, score: -1, nameIndices: [], subIndices: [] };
    }

    if (crossMatched && crossScore > bestScore) {
        bestScore = crossScore;
        nameIndices = [];
        for (let k in crossNameMap) nameIndices.push(parseInt(k, 10));
        nameIndices.sort(function(a, b) { return a - b; });
    }

    if (subText.length > 0) {
        for (let k in crossSubMap) subIndices.push(parseInt(k, 10));
        subIndices.sort(function(a, b) { return a - b; });
    }

    return {
        matched: true,
        score: bestScore,
        nameIndices: nameIndices,
        subIndices: subIndices
    };
}

function escapeHtml(str) {
    if (!str) return "";
    return str.replace(/&/g, "&amp;")
              .replace(/</g, "&lt;")
              .replace(/>/g, "&gt;")
              .replace(/"/g, "&quot;")
              .replace(/'/g, "&#039;");
}

function highlightText(text, indices, highlightColor) {
    if (!text) return "";
    if (!indices || indices.length === 0 || !highlightColor) {
        return escapeHtml(text);
    }

    let indexSet = {};
    for (let i = 0; i < indices.length; i++) {
        indexSet[indices[i]] = true;
    }

    let result = "";
    let isHighlighting = false;

    for (let i = 0; i < text.length; i++) {
        let escaped = escapeHtml(text[i]);
        if (indexSet[i]) {
            if (!isHighlighting) {
                result += "<font color='" + highlightColor + "'><b>";
                isHighlighting = true;
            }
            result += escaped;
        } else {
            if (isHighlighting) {
                result += "</b></font>";
                isHighlighting = false;
            }
            result += escaped;
        }
    }

    if (isHighlighting) {
        result += "</b></font>";
    }

    return result;
}
