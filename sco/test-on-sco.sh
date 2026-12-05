# Functional test for an rsync build on SCO OpenServer 5.0.7.
# Run on the SCO box:  sh test-on-sco.sh [path-to-rsync] [workdir]
# Defaults: /u1/rsync35 and /u1/s35
R="${1:-/u1/rsync35}"
W="${2:-/u1/s35}"

rm -rf "$W"; mkdir -p "$W/src/sub" "$W/dst"
echo one > "$W/src/f1"; echo two > "$W/src/sub/f2"
dd if=/dev/zero of="$W/src/big"  bs=1024 count=400 2>/dev/null
dd if=/dev/zero of="$W/src/huge" bs=1024 count=900 2>/dev/null
ln "$W/src/f1" "$W/src/f1hard"
ln -s f1 "$W/src/f1soft"
chmod 750 "$W/src/sub"

run() {
  desc="$1"; shift
  ( "$@" >/tmp/o.$$ 2>&1 & p=$!
    n=0; while [ $n -lt 40 ]; do kill -0 $p 2>/dev/null || break; sleep 1; n=`expr $n + 1`; done
    if kill -0 $p 2>/dev/null; then kill -9 $p; echo "$desc: HUNG, killed"; else
      wait $p; echo "$desc: exit=$?"; fi
    sed 's/^/    /' /tmp/o.$$; rm -f /tmp/o.$$ )
}

echo "== version =="
$R --version 2>&1 | head -2
$R --version 2>&1 | sed -n '5,8p'
echo
echo "== core transfer =="
run "initial -aH" $R -aH "$W/src/" "$W/dst/"
echo "  diff -r: `diff -r \"$W/src\" \"$W/dst\" >/dev/null 2>&1 && echo IDENTICAL || echo DIFFERS`"
echo "  hardlink: `find \"$W/dst\" -links 2 -name 'f1*' | wc -l | tr -d ' '` (expect 2)"
echo "  symlink: `test -L \"$W/dst/f1soft\" && echo yes || echo no`"
echo "  sub mode: `ls -ld \"$W/dst/sub\" | cut -c1-10` (expect drwxr-x---)"
echo three >> "$W/src/f1"
run "incremental" $R -aH "$W/src/" "$W/dst/"
rm "$W/src/sub/f2"
run "--delete" $R -aH --delete "$W/src/" "$W/dst/"
echo "  f2 gone: `test -f \"$W/dst/sub/f2\" && echo NO || echo yes`"
echo
echo "== numeric option parsing (strtoll) =="
rm -rf "$W/d2"; mkdir "$W/d2"
run "--max-size=500K" $R -a --max-size=500K "$W/src/" "$W/d2/"
echo "  big(400K) copied:   `test -f \"$W/d2/big\" && echo yes || echo no` (expect yes)"
echo "  huge(900K) skipped: `test -f \"$W/d2/huge\" && echo NO || echo yes` (expect yes)"
rm -rf "$W/d3"; mkdir "$W/d3"
run "--min-size=500K" $R -a --min-size=500K "$W/src/" "$W/d3/"
echo "  huge(900K) copied:  `test -f \"$W/d3/huge\" && echo yes || echo no` (expect yes)"
echo "  big(400K) skipped:  `test -f \"$W/d3/big\" && echo NO || echo yes` (expect yes)"
rm -rf "$W/d4"; mkdir "$W/d4"
run "--bwlimit=2000" $R -a --bwlimit=2000 "$W/src/big" "$W/d4/"
echo
echo "== max-size boundary (SCO SIZE_MAX is INT32_MAX, so 2^30-1) =="
for v in 1000000000 1073741823; do
  printf "  %-12s " $v
  $R -a --max-size=$v --dry-run "$W/src/" "$W/dst/" >/dev/null 2>&1 && echo accepted || echo rejected
done

echo
echo "== integer option overflow (needs the popt strtoll declaration) =="
for v in 30 2147483648 4294967296; do
  printf "  --timeout=%-12s " $v
  if $R -a --timeout=$v --dry-run "$W/src/" "$W/dst/" >/dev/null 2>&1; then
    echo "accepted"
  else
    echo "rejected"
  fi
done
echo "  (30 should be accepted; the two above INT_MAX should be rejected)"
