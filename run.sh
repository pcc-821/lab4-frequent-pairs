#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd "$(dirname "${BASH_SOURCE[0]}")"

rows="${1:-100000}"
min_count="${2:-8000}"
if [[ ! "$rows" =~ ^[1-9][0-9]*$ || ! "$min_count" =~ ^[1-9][0-9]*$ ]]; then
  printf '用法: bash run.sh [交易数（至少 4）] [最小支持度计数]\n' >&2
  exit 2
fi
if (( rows < 4 || min_count > rows )); then
  printf '交易数至少为 4，最小支持度计数不能大于交易数。\n' >&2
  exit 2
fi

default_fs="$(hdfs getconf -confKey fs.defaultFS)"
if [[ "$default_fs" != hdfs://* ]]; then
  printf '当前默认文件系统为 %s，请先加载之前的 HDFS 配置。\n' "$default_fs" >&2
  exit 1
fi
hdfs dfs -ls / >/dev/null

mkdir -p runs
run_dir="$(mktemp -d runs/run-XXXXXXXX)"
hdfs_run="/user/$(id -un)/lab4-frequent-pairs/${run_dir##*/}"
printf '本地目录: %s\nHDFS 目录: %s\n' "$run_dir" "$hdfs_run"
python3 generate.py "$run_dir/data" --rows "$rows"
wc -l "$run_dir"/data/*.txt

TIMEFORMAT='%3R'
{ time python3 mine.py serial "$min_count" "$run_dir"/data/*.txt > "$run_dir/serial.tsv"; } \
  2> "$run_dir/serial-seconds.txt"

hdfs dfs -mkdir -p "$hdfs_run/input"
hdfs dfs -put "$run_dir"/data/*.txt "$hdfs_run/input/"
{ time (
    mapred streaming \
      -D mapreduce.framework.name=yarn \
      -D mapreduce.job.name=lab4-frequent-item-pairs \
      -D mapreduce.job.reduces=2 \
      -files "$PWD/mine.py" \
      -input "$hdfs_run/input" \
      -output "$hdfs_run/output" \
      -mapper 'python3 mine.py mapper' \
      -reducer "python3 mine.py reducer $min_count" \
      2>&1 | tee "$run_dir/hadoop.log"
  ); } 2> "$run_dir/hadoop-seconds.txt"

hdfs dfs -test -e "$hdfs_run/output/_SUCCESS"
hdfs dfs -ls "$hdfs_run/output"
hdfs dfs -cat "$hdfs_run/output/part-*" | sort -t $'\t' -k1,1 > "$run_dir/parallel.tsv"

printf '\n交易数: %s，最小支持度计数: %s\n' "$rows" "$min_count"
printf '单机运行秒数: %s\n' "$( < "$run_dir/serial-seconds.txt" )"
printf 'Hadoop 作业提交至完成秒数: %s\n' "$( < "$run_dir/hadoop-seconds.txt" )"
printf '频繁商品对数: '
wc -l < "$run_dir/parallel.tsv"
printf '\n支持度计数最高的商品对（最多 10 个）\n'
sort -t $'\t' -k2,2nr -k1,1 "$run_dir/parallel.tsv" | sed -n '1,10p'
if cmp -s "$run_dir/serial.tsv" "$run_dir/parallel.tsv"; then
  printf '\nPASS: 单机与 Hadoop 输出逐字节一致。\n'
  sha256sum "$run_dir/serial.tsv" "$run_dir/parallel.tsv"
else
  diff -u "$run_dir/serial.tsv" "$run_dir/parallel.tsv"
  exit 1
fi
