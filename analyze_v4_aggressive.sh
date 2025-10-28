#!/bin/bash
# v4-激进版本测试分析脚本
# 用途：分析v4测试结果，对比轨迹、回环和关键帧指标

VERSION="v4-激进"

echo "=========================================="
echo "  $VERSION 测试结果分析"
echo "=========================================="
echo ""
echo "参数配置："
echo "  ✅ 地面约束：启用 + Huber鲁棒核"
echo "  ✅ fitness_score_thresh: 3.0 (v3:2.0, +50%)"
echo "  ✅ distance_thresh: 15.0m (v3:12.0m, +25%)"
echo "  ✅ keyframe_delta_trans: 0.6m (v3:0.4m, +50%)"
echo "  ✅ floor_edge_robust_kernel: Huber"
echo "  ✅ floor_edge_stddev: 15.0 (v3:5.0, 放宽3倍)"
echo ""
echo "预期目标："
echo "  - 关键帧密度: 140-160个 (vs v3的241个)"
echo "  - 回环成功率: 50-60% (vs v3的34%)"
echo "  - 轨迹稳定性: 无偏差（chi2稳定下降）"
echo ""
echo "=========================================="
echo ""

# 检查ROS是否运行并验证参数
echo "🔍 验证v4参数是否正确加载..."
if rosnode list >/dev/null 2>&1; then
    echo ""
    echo "【关键参数验证】"

    # 验证fitness_score
    PARAM_FITNESS=$(rosparam get /hdl_graph_slam_nodelet/fitness_score_thresh 2>/dev/null)
    if [ "$PARAM_FITNESS" = "3.0" ]; then
        echo "  ✅ fitness_score_thresh: $PARAM_FITNESS (正确)"
    else
        echo "  ❌ fitness_score_thresh: $PARAM_FITNESS (期望: 3.0)"
    fi

    # 验证distance_thresh
    PARAM_DISTANCE=$(rosparam get /hdl_graph_slam_nodelet/distance_thresh 2>/dev/null)
    if [ "$PARAM_DISTANCE" = "15.0" ]; then
        echo "  ✅ distance_thresh: $PARAM_DISTANCE (正确)"
    else
        echo "  ❌ distance_thresh: $PARAM_DISTANCE (期望: 15.0)"
    fi

    # 验证keyframe_delta_trans
    PARAM_KEYFRAME=$(rosparam get /hdl_graph_slam_nodelet/keyframe_delta_trans 2>/dev/null)
    if [ "$PARAM_KEYFRAME" = "0.6" ]; then
        echo "  ✅ keyframe_delta_trans: $PARAM_KEYFRAME (正确)"
    else
        echo "  ❌ keyframe_delta_trans: $PARAM_KEYFRAME (期望: 0.6)"
    fi

    # 验证地面约束启用
    PARAM_FLOOR=$(rosparam get /enable_floor_detection 2>/dev/null)
    if [ "$PARAM_FLOOR" = "true" ]; then
        echo "  ✅ enable_floor_detection: $PARAM_FLOOR (正确)"
    else
        echo "  ❌ enable_floor_detection: $PARAM_FLOOR (期望: true)"
    fi

    # 验证Huber鲁棒核
    PARAM_KERNEL=$(rosparam get /hdl_graph_slam_nodelet/floor_edge_robust_kernel 2>/dev/null)
    if [ "$PARAM_KERNEL" = "Huber" ]; then
        echo "  ✅ floor_edge_robust_kernel: $PARAM_KERNEL (正确)"
    else
        echo "  ❌ floor_edge_robust_kernel: $PARAM_KERNEL (期望: Huber)"
    fi

    echo ""
else
    echo "  ⚠️  ROS未运行，跳过参数验证"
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

echo "📊 关键帧统计:"
echo "  总关键帧数: $KEYFRAMES"

# 评估关键帧数量
if [ "$KEYFRAMES" -ge 140 ] && [ "$KEYFRAMES" -le 180 ]; then
    echo "  ✅ 关键帧数量：达标 ($KEYFRAMES在140-180范围内)"
    echo "     比v3的241个降低了 $(echo "scale=1; (241-$KEYFRAMES)*100/241" | bc)%"
elif [ "$KEYFRAMES" -lt 140 ]; then
    echo "  ⚠️  关键帧数量：偏少 ($KEYFRAMES < 140)"
    echo "     可能需要降低keyframe_delta_trans"
else
    echo "  ⚠️  关键帧数量：仍偏多 ($KEYFRAMES > 180)"
    echo "     考虑进一步提高keyframe_delta_trans"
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

    # 评估回环成功率
    RATE_INT=$(echo "$SUCCESS_RATE" | awk '{print int($1)}')
    if [ "$RATE_INT" -ge 50 ]; then
        echo "  ✅ 回环成功率：达标 (${SUCCESS_RATE}% ≥ 50%)"
        echo "     v4参数优化成功！比v3的34%提升了 $(echo "scale=1; $SUCCESS_RATE-34" | bc) 个百分点"
    elif [ "$RATE_INT" -ge 40 ]; then
        echo "  ⚠️  回环成功率：接近目标 (${SUCCESS_RATE}%，目标50-60%)"
        echo "     比v3的34%有改善，可尝试fitness_score_thresh提高到3.5"
    else
        echo "  ⚠️  回环成功率：低于预期 (${SUCCESS_RATE}% < 40%)"
        echo "     可能需要进一步调整参数"
    fi
else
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

# 🚨 关键：检查轨迹稳定性（chi2分析）
echo "=========================================="
echo "🚨 轨迹稳定性分析（最关键！）"
echo "=========================================="
echo ""

# 检查chi2变化
CHI2_LINES=$(grep "chi2: (before)" /tmp/hdl_graph_slam.log | tail -10)

if [ -z "$CHI2_LINES" ]; then
    echo "⚠️  未找到chi2数据"
else
    echo "最近10次图优化的chi2变化："
    echo ""

    BAD_COUNT=0
    GOOD_COUNT=0

    while IFS= read -r line; do
        BEFORE=$(echo "$line" | grep -oP 'chi2: \(before\)\K[^ ]+')
        AFTER=$(echo "$line" | grep -oP '\(after\)\K[^ ]+')

        # 检查是否有异常值
        if echo "$BEFORE $AFTER" | grep -qE "inf|-nan|nan"; then
            echo "  ❌ $BEFORE → $AFTER (异常值：inf/nan)"
            BAD_COUNT=$((BAD_COUNT+1))
        elif echo "$BEFORE $AFTER" | awk '{exit !($1 < $2)}'; then
            echo "  ❌ $BEFORE → $AFTER (增加！)"
            BAD_COUNT=$((BAD_COUNT+1))
        else
            echo "  ✅ $BEFORE → $AFTER (下降)"
            GOOD_COUNT=$((GOOD_COUNT+1))
        fi
    done <<< "$CHI2_LINES"

    echo ""

    if [ "$BAD_COUNT" -eq 0 ]; then
        echo "✅ 轨迹稳定性：优秀"
        echo "   所有优化都正常收敛，无inf/nan异常"
        echo "   地面约束+Huber鲁棒核工作正常！"
    elif [ "$BAD_COUNT" -le 2 ]; then
        echo "⚠️  轨迹稳定性：良好（有$BAD_COUNT次异常）"
        echo "   大部分优化正常，个别异常可接受"
    else
        echo "❌ 轨迹稳定性：有问题（$BAD_COUNT次异常）"
        echo "   地面约束可能仍有冲突"
        echo "   建议："
        echo "   1. 进一步放宽floor_edge_stddev到20.0"
        echo "   2. 或提高floor_edge_robust_kernel_size到3.0"
    fi
fi

echo ""
echo "=========================================="
echo "📈 版本对比总结"
echo "=========================================="
echo ""
echo "v0: 关键帧45个/20min (2.25/min), 回环~60%"
echo "v1: 关键帧115个/24min (4.79/min), 回环2.78%"
echo "v2: 关键帧112个/12min (9.33/min), 回环0%"
echo "v3: 关键帧241个, 回环34.48%"
echo "v4: 关键帧${KEYFRAMES}个, 回环${SUCCESS_RATE:-N/A}%"

echo ""
echo "=========================================="
echo "💡 测试总结"
echo "=========================================="
echo ""

# 综合评估
if [ "$BAD_COUNT" -eq 0 ] && [ "$RATE_INT" -ge 50 ] && [ "$KEYFRAMES" -le 180 ]; then
    echo "🎉 v4测试成功！"
    echo ""
    echo "✅ 轨迹稳定（无偏差）"
    echo "✅ 回环成功率达标（${SUCCESS_RATE}% ≥ 50%）"
    echo "✅ 关键帧密度合理（${KEYFRAMES}个）"
    echo ""
    echo "🏆 v4-激进方案达到预期目标！"
    echo "   地面约束+Huber鲁棒核成功解决了约束冲突问题"
elif [ "$BAD_COUNT" -eq 0 ]; then
    echo "✅ v4轨迹稳定性测试通过"
    echo ""
    echo "地面约束+Huber鲁棒核工作正常，无轨迹偏差"
    echo ""
    echo "下一步优化："
    if [ "$RATE_INT" -lt 50 ]; then
        echo "  1. 回环成功率${SUCCESS_RATE}%略低于目标50%"
        echo "     建议：fitness_score_thresh提高到3.5或4.0"
    fi
    if [ "$KEYFRAMES" -gt 180 ]; then
        echo "  2. 关键帧数${KEYFRAMES}偏多"
        echo "     建议：keyframe_delta_trans提高到0.7"
    fi
else
    echo "⚠️  v4测试发现问题"
    echo ""
    echo "问题："
    if [ "$BAD_COUNT" -gt 0 ]; then
        echo "  - 轨迹仍有$BAD_COUNT次chi2异常"
    fi
    echo ""
    echo "建议："
    echo "  1. 检查地面约束参数（可能需要进一步放宽）"
    echo "  2. 或考虑回退到v4-保守（禁用地面约束）"
fi

echo ""
echo "=========================================="
echo "📁 详细日志位置"
echo "=========================================="
echo ""
echo "  hdl_graph_slam: /tmp/hdl_graph_slam.log"
echo "  FAST-LIO: /tmp/fast_lio.log"
echo ""
echo "查看完整chi2历史："
echo "  grep 'chi2: (before)' /tmp/hdl_graph_slam.log"
echo ""
echo "查看best_score分布："
echo "  grep 'best_score:' /tmp/hdl_graph_slam.log | tail -20"
echo ""
echo "=========================================="
