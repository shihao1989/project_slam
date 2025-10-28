#!/bin/bash
# v3-A测试结果快速分析脚本

echo "=========================================="
echo "  v3-A测试结果分析"
echo "=========================================="
echo ""
echo "参数修正:"
echo "  fitness_score_thresh: 0.6 → 2.0 (大幅提高)"
echo "  keyframe_delta_trans: 0.35 → 0.4"
echo ""
echo "预期目标:"
echo "  关键帧密度: 6-7/min"
echo "  回环成功率: 50-70%"
echo ""
echo "=========================================="
echo ""

# 检查ROS是否运行并验证参数
echo "🔍 验证v3参数是否生效..."
if rosnode list >/dev/null 2>&1; then
    PARAM_VALUE=$(rosparam get /hdl_graph_slam_nodelet/fitness_score_thresh 2>/dev/null)
    if [ -n "$PARAM_VALUE" ]; then
        echo "  实际运行参数: fitness_score_thresh = $PARAM_VALUE"
        if [ "$PARAM_VALUE" != "2.0" ]; then
            echo "  ⚠️  警告！参数值不正确（应该是2.0）"
            echo "  这次测试使用的是旧参数，结果可能不准确"
            echo "  请停止系统，重启后重新测试"
            echo ""
        else
            echo "  ✅ 参数正确！"
            echo ""
        fi
    else
        echo "  ⚠️  无法获取参数值（节点可能未运行）"
        echo ""
    fi
else
    echo "  ⚠️  ROS未运行，无法验证参数"
    echo "  如果这是离线分析，请确认测试时参数正确"
    echo ""
fi

# 检查日志文件
if [ ! -f /tmp/hdl_graph_slam.log ]; then
    echo "❌ 错误: /tmp/hdl_graph_slam.log 不存在"
    echo "请确认系统已运行测试"
    exit 1
fi

# 统计关键帧
KEYFRAMES_RAW=$(grep "flush_keyframe_queue - keyframes len:" /tmp/hdl_graph_slam.log | tail -1 | awk '{print $NF}')
KEYFRAMES=$(echo "$KEYFRAMES_RAW" | sed 's/len://g' | grep -oE '[0-9]+' || echo 0)

# 统计FAST-LIO扫描数（v3测试后的文件）
SCANS=$(find /home/jgc/catkin_ws/src/FAST_LIO/PCD -name "*.pcd" -newermt "2025-10-23 10:12" 2>/dev/null | wc -l)

echo "📊 关键帧统计:"
echo "  总关键帧数: $KEYFRAMES"
echo "  FAST-LIO扫描: $SCANS"

if [ -n "$KEYFRAMES" ] && [ "$SCANS" -gt 0 ]; then
    RATE=$(echo "scale=2; $KEYFRAMES * 100 / $SCANS" | bc)
    echo "  关键帧接受率: ${RATE}%"
fi

echo ""

# 统计回环检测
LOOP_ATTEMPTS=$(grep -c "loop detection" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)
LOOP_FOUND=$(grep -c "loop found" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)
LOOP_NOT_FOUND=$(grep -c "loop not found" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)

echo "🔁 回环检测统计:"
echo "  尝试次数: $LOOP_ATTEMPTS"
echo "  成功次数: $LOOP_FOUND"
echo "  失败次数: $LOOP_NOT_FOUND"

if [ "$LOOP_ATTEMPTS" -gt 0 ]; then
    SUCCESS_RATE=$(echo "scale=2; $LOOP_FOUND * 100 / $LOOP_ATTEMPTS" | bc)
    echo "  成功率: ${SUCCESS_RATE}%"
else
    SUCCESS_RATE="0"
    echo "  成功率: 0% (无尝试)"
fi

echo ""

# Pose Graph统计
LAST_GRAPH=$(grep "nodes:" /tmp/hdl_graph_slam.log | tail -1)
if [ -n "$LAST_GRAPH" ]; then
    NODES=$(echo "$LAST_GRAPH" | awk '{print $2}')
    EDGES=$(echo "$LAST_GRAPH" | awk '{print $4}')
    echo "🗺️  Pose Graph:"
    echo "  节点数: $NODES"
    echo "  边数: $EDGES"
else
    echo "🗺️  Pose Graph: 无数据"
fi

echo ""
echo "=========================================="
echo "📈 版本对比"
echo "=========================================="
echo ""
echo "v0: 关键帧45个/20min (2.25/min), 回环~60% (11/18)"
echo "v1: 关键帧115个/24min (4.79/min), 回环2.78% (2/72)"
echo "v2: 关键帧112个/12min (9.33/min), 回环0% (0/58)"
echo "v3: 关键帧${KEYFRAMES}个, 回环${SUCCESS_RATE}%"

echo ""
echo "=========================================="
echo "🎯 评估"
echo "=========================================="
echo ""

# 评估关键帧密度（假设20分钟测试）
if [ "$KEYFRAMES" -ge 80 ] && [ "$KEYFRAMES" -le 140 ]; then
    echo "  ✅ 关键帧数量: 达标 ($KEYFRAMES在80-140范围内)"
elif [ "$KEYFRAMES" -ge 60 ]; then
    echo "  ⚠️  关键帧数量: 可接受 ($KEYFRAMES)"
else
    echo "  ❌ 关键帧数量: 不足 ($KEYFRAMES < 60)"
fi

# 评估回环成功率
if [ "$SUCCESS_RATE" != "N/A" ]; then
    RATE_INT=$(echo "$SUCCESS_RATE" | awk '{print int($1)}')
    if [ "$RATE_INT" -ge 50 ]; then
        echo "  ✅ 回环成功率: 达标 (${SUCCESS_RATE}% ≥ 50%)"
        echo "     → v3参数修正成功！"
    elif [ "$RATE_INT" -ge 20 ]; then
        echo "  ⚠️  回环成功率: 改善中 (${SUCCESS_RATE}%，比v2的0%有显著改善)"
        echo "     → 建议进一步放宽fitness_score_thresh至2.5-3.0"
    elif [ "$RATE_INT" -ge 5 ]; then
        echo "  ⚠️  回环成功率: 略有改善 (${SUCCESS_RATE}% vs v2的0%)"
        echo "     → 可能需要检查测试路线或进一步调整参数"
    else
        echo "  ❌ 回环成功率: 仍然过低 (${SUCCESS_RATE}%)"
        echo "     → 需要深入分析best_score实际值"
    fi
else
    echo "  ⏳ 回环成功率: 尚无数据"
fi

echo ""
echo "=========================================="
echo "🔍 深入分析"
echo "=========================================="
echo ""

# 查看实际的best_score值
echo "最近10次回环的best_score值:"
grep "best_score:" /tmp/hdl_graph_slam.log | tail -10 | while read line; do
    SCORE=$(echo "$line" | grep -oE "[0-9]+\.[0-9]+" | head -1)
    if [ -n "$SCORE" ]; then
        COMPARE=$(echo "$SCORE > 2.0" | bc -l)
        if [ "$COMPARE" -eq 1 ]; then
            echo "  - $SCORE (>2.0 被拒绝 ❌)"
        else
            echo "  - $SCORE (≤2.0 接受 ✅)"
        fi
    fi
done

echo ""
echo "=========================================="
echo "💡 下一步建议"
echo "=========================================="
echo ""

if [ "$RATE_INT" -ge 50 ]; then
    echo "✅ v3测试成功！回环成功率达到预期"
    echo ""
    echo "建议下一步:"
    echo "  1. 微调参数争取更高成功率 (fitness_score_thresh: 2.0 → 2.5)"
    echo "  2. 或进入方案B（代码级优化）追求85%目标"
elif [ "$RATE_INT" -ge 20 ]; then
    echo "⚠️  v3有改善但未达最佳"
    echo ""
    echo "建议下一步:"
    echo "  1. 继续放宽阈值: fitness_score_thresh: 2.0 → 3.0"
    echo "  2. 或扩大搜索范围: distance_thresh: 12.0 → 15.0"
else
    echo "❌ v3改善不明显"
    echo ""
    echo "建议下一步:"
    echo "  1. 检查测试路线是否真的形成闭环（偏差<5m）"
    echo "  2. 分析best_score实际值，确定合理阈值"
    echo "  3. 考虑进入方案B（代码级优化）"
fi

echo ""
echo "=========================================="
