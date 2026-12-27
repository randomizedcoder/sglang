# The first argument is a link farm of LLVM modules, one per source file.
export LC_ALL=C
out=$2
mkdir -p "$out/raw"
ln -s "$1" "$out/ir"
cd "$out" || exit 1
printf 'module\tfunctions\tinstructions\tdiagnostics\n' > coverage.tsv

for ir in ir/*.ll; do
    module=${ir##*/}
    echo "Checking $module"
    json="raw/$module.json"
    status=0
    borrir check --escape-on-call --assume-external-reads --format json "$ir" > "$json" || status=$?

    # Exit 1 can mean either findings or failure. A parse failure is E0000.
    if (( status > 1 )) || ! jq -es '
        length == 1 and (.[0] |
            (.functions_checked > 0) and (.instructions_checked > 0) and
            (.diagnostics | type == "array") and
            all(.diagnostics[]; .code != "E0000"))
    ' "$json" > /dev/null; then
        echo "borrir failed on $module (exit $status)" >&2
        jq '.diagnostics[:3]' "$json" >&2
        exit 1
    fi

    jq -r '[.file, .functions_checked, .instructions_checked, (.diagnostics | length)] | @tsv' \
        "$json" >> coverage.tsv

    # For leaks, locate the allocation instead of the return instruction.
    jq -r '.diagnostics[] | [
        (if .code == "E0007" then .secondary[0].span.line else null end // .span.line),
        .code, .message, .span.line
    ] | @tsv' "$json" | gawk -f "$SOURCE_MAP" - "$ir" >> report.tsv
done

sort -o report.tsv report.tsv
: > unique.txt
: > aliasing.txt
gawk -F '\t' '!seen[$1, $2]++ {
    target = ($2 ~ /^E000[12578]$/) ? "unique.txt" : "aliasing.txt"
    print $1, $2 > target
}' report.tsv
wc -l < unique.txt > count.txt
{
    gawk 'NR > 1 { functions += $2; instructions += $3; diagnostics += $4 }
        END {
            print "Modules checked:", NR - 1
            print "Functions checked:", functions
            print "Instructions checked:", instructions
            print "Raw diagnostics (including dependencies):", diagnostics
        }' coverage.tsv
    echo "SGLang ownership sites: $(cat count.txt)"
    echo "SGLang aliasing and provenance sites: $(wc -l < aliasing.txt)"
} | tee summary.txt
