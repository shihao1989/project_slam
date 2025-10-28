#!/bin/bash
# 实时SLAM测试监控
# 持续监控关键事件并记录

MONITOR_LOG="/tmp/slam_test_monitor.log"
START_TIME=$(date '+%s')

echo "=========================================="
echo "  SLAM测试实时监控"
echo "  开始时间: $(date '+%Y-%m-%d %H:%M:%S')"
echo "=========================================="
echo ""

# 初始化监控日志
echo "=== SLAM测试监控日志 ===" > $MONITOR_LOG
echo "开始时间: $(date '+%Y-%m-%d %H:%M:%S')" >> $MONITOR_LOG
echo "" >> $MONITOR_LOG

# 初始计数
LAST_ERROR_COUNT=0
LAST_LOOP_COUNT=0
LAST_KEYFRAME_COUNT=0
CHECK_INTERVAL=3

echo "📊 监控指标:"
echo "  - Transform错误"
echo "  - 回环检测"
echo "  - 关键帧生成"
echo "  - 图优化性能"
echo ""
echo "按 Ctrl+C 停止监控"
echo ""
echo "=========================================="
echo ""

while true; do
    CURRENT_TIME=$(date '+%s')
    ELAPSED=$((CURRENT_TIME - START_TIME))
    ELAPSED_MIN=$((ELAPSED / 60))
    ELAPSED_SEC=$((ELAPSED % 60))

    # 检查transform错误
    ERROR_COUNT=$(grep -c "too large transform" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)
    if [ $ERROR_COUNT -gt $LAST_ERROR_COUNT ]; then
        NEW_ERRORS=$((ERROR_COUNT - LAST_ERROR_COUNT))
        echo "⚠️  [$(date '+%H:%M:%S')] 检测到 $NEW_ERRORS 个新transform错误"
        tail -5 /tmp/hdl_graph_slam.log | grep "too large transform" | tail -1 >> $MONITOR_LOG
        LAST_ERROR_COUNT=$ERROR_COUNT
    fi

    # 检查回环检测
    LOOP_COUNT=$(grep -c "loop found!!" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)
    if [ $LOOP_COUNT -gt $LAST_LOOP_COUNT ]; then
        echo "✅ [$(date '+%H:%M:%S')] 检测到回环闭合！(总计: $LOOP_COUNT)"
        echo "[$(date '+%H:%M:%S')] 回环 #$LOOP_COUNT" >> $MONITOR_LOG
        tail -10 /tmp/hdl_graph_slam.log | grep -A 2 "loop found!!" | tail -3 >> $MONITOR_LOG
        LAST_LOOP_COUNT=$LOOP_COUNT
    fi

    # 检查关键帧（每30秒检查一次）
    if [ $((ELAPSED % 30)) -eq 0 ]; then
        # 尝试从markers话题获取关键帧数
        timeout 2 rostopic echo /hdl_graph_slam/markers --noarr -n 1 2>/dev/null > /tmp/kf_check.txt
        if grep -q "points:" /tmp/kf_check.txt 2>/dev/null; then
            KF_COUNT=$(grep -A 1 "points:" /tmp/kf_check.txt | grep -o "length: [0-9]*" | awk '{print $2}' | head -1)
            if [ -n "$KF_COUNT" ] && [ $KF_COUNT -gt $LAST_KEYFRAME_COUNT ]; then
                NEW_KF=$((KF_COUNT - LAST_KEYFRAME_COUNT))
                echo "📍 [$(date '+%H:%M:%S')] 新增 $NEW_KF 个关键帧 (总计: $KF_COUNT)"
                echo "[$(date '+%H:%M:%S')] 关键帧: $KF_COUNT" >> $MONITOR_LOG
                LAST_KEYFRAME_COUNT=$KF_COUNT
            fi
        fi
        rm -f /tmp/kf_check.txt
    fi

    # 每60秒显示一次总结
    if [ $((ELAPSED % 60)) -eq 0 ] && [ $ELAPSED -gt 0 ]; then
        echo ""
        echo "--- 运行时间: ${ELAPSED_MIN}分${ELAPSED_SEC}秒 ---"
        echo "  Transform错误: $ERROR_COUNT"
        echo "  回环次数: $LOOP_COUNT"
        echo "  关键帧数: ${LAST_KEYFRAME_COUNT:-等待中}"
        echo ""
    fi

    sleep $CHECK_INTERVAL
done
