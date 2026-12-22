#!/bin/zsh
# report.sh [runs] [extra args]: the pacing report, one process per skill level, printed as one table
HERE=${0:A:h}; GODOT=${HERE:h}; GODOT=${GODOT:h}
RUNS=${1:-4}; shift 2>/dev/null
OUT=$(mktemp -d)
for lvl in newcomer average good; do
	(cd $GODOT && godot --headless --fixed-fps 60 --path . -s tests/robot/report.gd -- levels=$lvl runs=$RUNS $@ 2>&1 | grep -E "^(newcomer|average|good|      seed)" > $OUT/$lvl.txt) &
done
wait
echo "lvl      day  quota ship  met%  rej  1st  toy-s  gap  peak >2s  lost%  aura   stops"
cat $OUT/newcomer.txt $OUT/average.txt $OUT/good.txt
rm -rf $OUT
