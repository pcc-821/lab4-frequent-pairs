# 实验四 并行频繁商品对挖掘

对同一批购物篮交易，分别用单机 Python 和 Hadoop Streaming 统计频繁二项集。支持度计数是同时包含两个商品的交易数。每笔交易先去重，每个无序商品对在一笔交易里最多计一次。输出每行为 `商品1,商品2 + Tab + 支持度计数`，保留达到阈值的商品对。

## 在 Ubuntu 虚拟机中运行

解压后进入 `lab4-frequent-pairs`。沿用实验二的 Hadoop 3.4.3 和 Java 环境，Python 只用标准库。

```bash
hadoop version
python3 --version
jps
hdfs getconf -confKey fs.defaultFS
hdfs dfs -ls /
yarn node -list
```

如果 HDFS 或 YARN 尚未启动，使用原来的当前用户启动脚本 `start-dfs.sh` 和 `start-yarn.sh`，再检查 `jps`。已有 NameNode 无需重新格式化。

```bash
bash run.sh
```

默认生成 100,000 笔模拟交易，分为 4 个文本文件，商品目录有 20 种商品，随机种子为 42。生成时提高部分商品对的共同出现概率。最小支持度计数 8,000 对应支持度比例 8%。可以先用 `bash run.sh 1000 80` 验证流程。每次运行创建独立 HDFS 和本地路径，终端会打印路径。

## 两种实现

1. 单机版在一个 Python 进程中顺序读取分片，枚举二项组合，累加全局计数并输出结果。
2. Hadoop 版使用 HDFS 存放分片，YARN 调度 MapReduce。每个 Mapper 对分片局部计数，Shuffle 按商品对分组，两个 Reducer 分区处理商品对并汇总计数。达到阈值后才输出。HDFS 各分区输出合并并按键排序后，用 `cmp` 与单机结果逐字节比较。

给定一个商品对，全部交易中的支持度计数等于各分片中的支持度计数之和。局部计数不能提前用全局阈值过滤。默认数据每个 Mapper 最多同时维护 190 个不同商品对，内存开销可控。

## 截图与报告

- 截图一保留交易数以及四个分片的行数。截图二保留 YARN 作业 ID、成功信息和 MapReduce 计数器。截图三保留 HDFS 中的 `_SUCCESS`、频繁商品对和 `PASS`，或将这些结果分两张截图。
- 可使用终端打印的本地目录，在 `hadoop.log` 中查找 `Launched map tasks` 和 `Launched reduce tasks`，在 `parallel.tsv` 中复制真实结果。若需要从终端重现相等证据，可对 `serial.tsv` 和 `parallel.tsv` 执行 `cmp` 或 `sha256sum`。
- 写入两种实现的实际用时。脚本计量单机命令用时与 Hadoop 从提交到完成的用时，HDFS 上传、下载和结果排序比较在 Hadoop 计时之外。伪分布式运行可能比单机慢，尤其是在小数据集上。
- 建议新建独立公开 GitHub 仓库保存本工程。上传前用 `git status` 确认 `runs/` 未纳入提交。把真实仓库链接写入报告，按课程要求导出 PDF。

## 小样本手工验证

```bash
python3 mine.py serial 2 sample.txt
python3 mine.py mapper < sample.txt | LC_ALL=C sort | python3 mine.py reducer 2
```

两条命令均应输出 `a,b` 的支持度计数 3，以及 `b,c` 的支持度计数 2。第二条仅检查 Mapper 和 Reducer 的文本处理。
