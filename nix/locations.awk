# Input 1 is a diagnostic table keyed by IR line. Input 2 is clang's textual IR.
BEGIN { FS = OFS = "\t" }
ARGIND == 1 {
    line[++count] = $1
    detail[count] = $2 OFS $3 OFS ARGV[2] ":" $4
    wanted[$1] = 1
    next
}

# An invoke's debug location follows its operand list on the next line.
FNR in wanted { start = FNR }
start && match($0, /!dbg !([0-9]+)/, m) {
    location[start] = m[1]
    start = 0
}
start && !/ invoke / { start = 0 }

# Clang's line tables connect a DILocation to a file through lexical scopes.
match($0, /^!([0-9]+) = (distinct )?!DI/, m) {
    id = m[1]
    if (match($0, /filename: "([^"]+)"/, m)) file[id] = m[1]
    if (match($0, /file: !([0-9]+)/, m) || match($0, /scope: !([0-9]+)/, m)) parent[id] = m[1]
    if (match($0, /line: ([0-9]+)/, m)) row[id] = m[1]
    if (match($0, /column: ([0-9]+)/, m)) col[id] = m[1]
    if (match($0, /inlinedAt: !([0-9]+)/, m)) caller[id] = m[1]
}

END {
    for (i = 1; i <= count; ++i) {
        for (loc = location[line[i]]; loc != ""; loc = caller[loc]) {
            scope = loc
            while (scope in parent) scope = parent[scope]
            if (file[scope] ~ /^python\/sglang\// && row[loc] > 0) {
                print file[scope] ":" row[loc] ":" (col[loc] + 0), detail[i]
                break
            }
        }
    }
}
