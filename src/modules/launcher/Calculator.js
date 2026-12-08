.pragma library

var CONSTANTS = {
    pi: Math.PI,
    tau: Math.PI * 2,
    e: Math.E
};

var FUNCTIONS = {
    sqrt: function(a) { return Math.sqrt(a); },
    abs: function(a) { return Math.abs(a); },
    round: function(a) { return Math.round(a); },
    floor: function(a) { return Math.floor(a); },
    ceil: function(a) { return Math.ceil(a); },
    sin: function(a) { return Math.sin(a); },
    cos: function(a) { return Math.cos(a); },
    tan: function(a) { return Math.tan(a); },
    asin: function(a) { return Math.asin(a); },
    acos: function(a) { return Math.acos(a); },
    atan: function(a) { return Math.atan(a); },
    log: function(a) { return Math.log10 ? Math.log10(a) : Math.log(a) / Math.LN10; },
    log2: function(a) { return Math.log2 ? Math.log2(a) : Math.log(a) / Math.LN2; },
    ln: function(a) { return Math.log(a); },
    exp: function(a) { return Math.exp(a); },
    min: function() { return Math.min.apply(null, arguments); },
    max: function() { return Math.max.apply(null, arguments); },
    pow: function(a, b) { return Math.pow(a, b); }
};

function tokenize(input) {
    var tokens = [];
    var i = 0;
    var len = input.length;

    while (i < len) {
        var ch = input[i];

        if (/\s/.test(ch)) {
            i++;
            continue;
        }

        // Hex (0x...) or binary (0b...)
        if (ch === "0" && i + 1 < len && (input[i + 1] === "x" || input[i + 1] === "X" || input[i + 1] === "b" || input[i + 1] === "B")) {
            var radix = (input[i + 1] === "x" || input[i + 1] === "X") ? 16 : 2;
            var start = i + 2;
            var end = start;
            var rx = radix === 16 ? /[0-9a-fA-F_]/ : /[01_]/;
            while (end < len && rx.test(input[end]))
                end++;
            var digits = input.slice(start, end).replace(/_/g, "");
            if (digits.length === 0)
                return null;
            tokens.push({ type: "num", value: parseInt(digits, radix), prefixed: true });
            i = end;
            continue;
        }

        // Decimal / scientific number
        if (/[0-9]/.test(ch) || (ch === "." && i + 1 < len && /[0-9]/.test(input[i + 1]))) {
            var numStart = i;
            var hasDot = false;
            while (i < len && (/[0-9_]/.test(input[i]) || (!hasDot && input[i] === "."))) {
                if (input[i] === ".")
                    hasDot = true;
                i++;
            }
            if (i < len && (input[i] === "e" || input[i] === "E")) {
                var expPos = i;
                i++;
                if (i < len && (input[i] === "+" || input[i] === "-"))
                    i++;
                var expDigitsStart = i;
                while (i < len && /[0-9]/.test(input[i]))
                    i++;
                if (i === expDigitsStart)
                    i = expPos;
            }
            var rawNum = input.slice(numStart, i).replace(/_/g, "");
            var val = Number(rawNum);
            if (isNaN(val))
                return null;
            tokens.push({ type: "num", value: val, prefixed: false });
            continue;
        }

        // Identifier (constant or function)
        if (/[a-zA-Z]/.test(ch)) {
            var idStart = i;
            while (i < len && /[a-zA-Z0-9]/.test(input[i]))
                i++;
            var name = input.slice(idStart, i).toLowerCase();
            if (!CONSTANTS.hasOwnProperty(name) && !FUNCTIONS.hasOwnProperty(name))
                return null;
            tokens.push({ type: "id", value: name });
            continue;
        }

        // Power **
        if (ch === "*" && i + 1 < len && input[i + 1] === "*") {
            tokens.push({ type: "op", value: "^" });
            i += 2;
            continue;
        }

        if ("+-*/%^".indexOf(ch) !== -1) {
            tokens.push({ type: "op", value: ch });
            i++;
            continue;
        }

        if (ch === "(" || ch === ")" || ch === ",") {
            tokens.push({ type: ch, value: ch });
            i++;
            continue;
        }

        return null;
    }

    return tokens;
}

function isPrimaryStart(tok) {
    return tok && (tok.type === "num" || tok.type === "id" || tok.type === "(");
}

function formatNumber(n) {
    if (typeof n !== "number" || !isFinite(n) || isNaN(n))
        return null;
    if (Math.abs(n) < 1e-12)
        return "0";
    var cleaned = Number(n.toPrecision(12));
    return String(cleaned);
}

function evaluate(rawInput, forceCalc) {
    if (!rawInput)
        return null;

    var trimmed = rawInput.trim();
    if (trimmed.length === 0)
        return null;

    // Normalize "15% of 240" -> "(15 / 100) * (240)"
    var normalized = trimmed.replace(/([0-9._]+)\s*%\s+of\s+(.+)/i, "($1 / 100) * ($2)");

    var tokens = tokenize(normalized);
    if (!tokens || tokens.length === 0)
        return null;

    // In unified mode (without '=' prefix), require a real expression so plain words/numbers
    // like "e" or "42" don't falsely hijack app search.
    if (!forceCalc) {
        var hasOp = false;
        var hasFunc = false;
        var hasPrefixed = false;
        for (var k = 0; k < tokens.length; k++) {
            if (tokens[k].type === "op")
                hasOp = true;
            else if (tokens[k].type === "id" && FUNCTIONS.hasOwnProperty(tokens[k].value))
                hasFunc = true;
            else if (tokens[k].type === "num" && tokens[k].prefixed)
                hasPrefixed = true;
        }
        if (!hasOp && !hasFunc && !hasPrefixed)
            return null;
    }

    var pos = 0;
    function peek() { return pos < tokens.length ? tokens[pos] : null; }
    function consume() { return tokens[pos++]; }

    function parseExpr() {
        var left = parseTerm();
        while (peek() && peek().type === "op" && (peek().value === "+" || peek().value === "-")) {
            var op = consume().value;
            var right = parseTerm();
            left = op === "+" ? (left + right) : (left - right);
        }
        return left;
    }

    function parseTerm() {
        var left = parseUnary();
        while (peek()) {
            var t = peek();
            if (t.type === "op" && (t.value === "*" || t.value === "/" || t.value === "%")) {
                var op = consume().value;
                var right = parseUnary();
                if (op === "*")
                    left = left * right;
                else if (op === "/")
                    left = left / right;
                else
                    left = left % right;
            } else if (isPrimaryStart(t)) {
                // Implicit multiplication: 2pi, 2(3+4), (2)(3)
                left = left * parsePower();
            } else {
                break;
            }
        }
        return left;
    }

    function parseUnary() {
        if (peek() && peek().type === "op" && (peek().value === "+" || peek().value === "-")) {
            var op = consume().value;
            var val = parseUnary();
            return op === "-" ? -val : val;
        }
        return parsePower();
    }

    function parsePower() {
        var base = parsePostfix();
        if (peek() && peek().type === "op" && peek().value === "^") {
            consume();
            var exp = parseUnary(); // Right-associative and allows 2^-3
            return Math.pow(base, exp);
        }
        return base;
    }

    function parsePostfix() {
        var val = parsePrimary();
        while (peek() && peek().type === "op" && peek().value === "%") {
            var next = (pos + 1 < tokens.length) ? tokens[pos + 1] : null;
            if (!isPrimaryStart(next)) {
                consume();
                val = val / 100;
            } else {
                break;
            }
        }
        return val;
    }

    function parsePrimary() {
        var t = peek();
        if (!t)
            throw new Error("Unexpected end");

        if (t.type === "num") {
            consume();
            return t.value;
        }

        if (t.type === "id") {
            consume();
            if (FUNCTIONS.hasOwnProperty(t.value)) {
                if (!peek() || peek().type !== "(")
                    throw new Error("Expected '(' after function");
                consume();
                var args = [];
                if (peek() && peek().type !== ")") {
                    args.push(parseExpr());
                    while (peek() && peek().type === ",") {
                        consume();
                        args.push(parseExpr());
                    }
                }
                if (!peek() || peek().type !== ")")
                    throw new Error("Expected ')'");
                consume();
                if (args.length === 0)
                    throw new Error("Empty function args");
                return FUNCTIONS[t.value].apply(null, args);
            }
            if (CONSTANTS.hasOwnProperty(t.value))
                return CONSTANTS[t.value];
            throw new Error("Unknown identifier");
        }

        if (t.type === "(") {
            consume();
            var inner = parseExpr();
            if (!peek() || peek().type !== ")")
                throw new Error("Missing ')'");
            consume();
            return inner;
        }

        throw new Error("Unexpected token");
    }

    try {
        var result = parseExpr();
        if (pos !== tokens.length)
            return null;
        var formatted = formatNumber(result);
        if (formatted === null)
            return null;
        return {
            expression: trimmed,
            value: result,
            formatted: formatted
        };
    } catch (e) {
        return null;
    }
}
