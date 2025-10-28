#!/bin/bash

# 回环检测实时监控脚本
# 监控回环接受/拒绝情况，统计分数分布

echo "=========================================="
echo "  FAST-LIO-SAM 回环检测实时监控"
echo "  按 Ctrl+C 停止"
echo "=========================================="
echo ""

LOG_FILE="/tmp/fast_lio_sam.log"
STATS_FILE="/tmp/loop_stats_$(date +%H%M%S).txt"

# 初始化计数器
accepted_count=0
rejected_count=0
last_line=0

echo "开始时间: $(date)" > "$STATS_FILE"
echo "ICP阈值: $(rosparam get /icp/icp_score_threshold)" >> "$STATS_FILE"
echo "搜索半径: $(rosparam get /loop/loop_detection_radius)m" >> "$STATS_FILE"
echo "" >> "$STATS_FILE"

# 持续监控
while true; do
    # 只读取新的日志行
    current_lines=$(wc -l < "$LOG_FILE" 2>/dev/null || echo 0)

    if [ $current_lines -gt $last_line ]; then
        # 提取新行
        new_content=$(tail -n +$((last_line + 1)) "$LOG_FILE" | head -n $((current_lines - last_line)))

        # 检查回环接受
        accepted=$(echo "$new_content" | grep "Loop closure accepted")
        if [ -n "$accepted" ]; then
            while IFS= read -r line; do
                score=$(echo "$line" | grep -oP 'Score: \K[0-9.]+')
                timestamp=$(date +"%H:%M:%S")

                if (( $(echo "$score > 0.5" | bc -l) )); then
                    echo "⚠️  [$timestamp] 接受高分回环: Score=$score (超过阈值!)"
                    echo "[$timestamp] HIGH SCORE ACCEPTED: $score" >> "$STATS_FILE"
                else
                    echo "✅ [$timestamp] 回环接受: Score=$score"
                    echo "[$timestamp] Accepted: $score" >> "$STATS_FILE"
                fi

                accepted_count=$((accepted_count + 1))
            done <<< "$accepted"
        fi

        # 检查回环拒绝
        rejected=$(echo "$new_content" | grep "Loop closure rejected")
        if [ -n "$rejected" ]; then
            while IFS= read -r line; do
                score=$(echo "$line" | grep -oP 'Score: \K[0-9.]+')
                timestamp=$(date +"%H:%M:%S")

                echo "❌ [$timestamp] 回环拒绝: Score=$score"
                echo "[$timestamp] Rejected: $score" >> "$STATS_FILE"

                rejected_count=$((rejected_count + 1))
            done <<< "$rejected"
        fi

        last_line=$current_lines
    fi

    # 每10秒显示统计
    if [ $((SECONDS % 10)) -eq 0 ]; then
        total=$((accepted_count + rejected_count))
        if [ $total -gt 0 ]; then
            reject_rate=$(awk "BEGIN {printf \"%.1f\", ($rejected_count/$total)*100}")
            echo ""
            echo "--- 统计 ($(date +%H:%M:%S)) ---"
            echo "接受: $accepted_count | 拒绝: $rejected_count | 拒绝率: ${reject_rate}%"
            echo ""
        fi
    fi

    sleep 0.5
done
