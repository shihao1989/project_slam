#!/bin/bash
# 参数验证脚本 - 确保hdl_graph_slam参数正确加载
# 用途：启动系统后验证关键参数是否生效
# 使用：./verify_params.sh [v3b|v4-conservative|v4-aggressive]

VERSION=${1:-v3b}

echo "=========================================="
echo "  hdl_graph_slam 参数验证工具"
echo "=========================================="
echo ""
echo "验证版本: $VERSION"
echo ""

# 等待节点启动
echo "⏳ 等待hdl_graph_slam节点启动..."
RETRY=0
while [ $RETRY -lt 30 ]; do
    if rosnode list 2>/dev/null | grep -q hdl_graph_slam_nodelet; then
        echo "✅ 节点已启动"
        break
    fi
    sleep 1
    RETRY=$((RETRY+1))
done

if [ $RETRY -eq 30 ]; then
    echo "❌ 错误: hdl_graph_slam节点未启动"
    echo "请先运行: ./start_full_slam.sh indoor"
    exit 1
fi

echo ""
echo "🔍 验证关键参数..."
echo ""

PASS=0
FAIL=0

# 定义期望值
case $VERSION in
    v3b)
        EXPECTED_FITNESS="2.0"
        EXPECTED_DISTANCE="12.0"
        EXPECTED_KEYFRAME="0.4"
        EXPECTED_FLOOR="false"
        ;;
    v4-conservative)
        EXPECTED_FITNESS="2.5"
        EXPECTED_DISTANCE="12.0"
        EXPECTED_KEYFRAME="0.5"
        EXPECTED_FLOOR="false"
        ;;
    v4-aggressive)
        EXPECTED_FITNESS="3.0"
        EXPECTED_DISTANCE="15.0"
        EXPECTED_KEYFRAME="0.6"
        EXPECTED_FLOOR="true"
        ;;
    *)
        echo "❌ 未知版本: $VERSION"
        echo "支持的版本: v3b, v4-conservative, v4-aggressive"
        exit 1
        ;;
esac

# 验证函数
verify_param() {
    local PARAM_NAME=$1
    local EXPECTED=$2
    local PARAM_PATH="/hdl_graph_slam_nodelet/$PARAM_NAME"

    ACTUAL=$(rosparam get $PARAM_PATH 2>/dev/null)

    if [ -z "$ACTUAL" ]; then
        echo "  ❌ $PARAM_NAME: 无法读取（参数不存在？）"
        FAIL=$((FAIL+1))
        return 1
    fi

    # 浮点数比较（允许小误差）
    if echo "$EXPECTED $ACTUAL" | awk '{exit !($1 == $2)}'; then
        echo "  ✅ $PARAM_NAME: $ACTUAL (正确)"
        PASS=$((PASS+1))
        return 0
    else
        echo "  ❌ $PARAM_NAME: $ACTUAL (期望: $EXPECTED)"
        FAIL=$((FAIL+1))
        return 1
    fi
}

# 验证布尔参数
verify_bool_param() {
    local PARAM_NAME=$1
    local EXPECTED=$2

    # 检查全局参数（arg）
    ACTUAL=$(rosparam get /enable_floor_detection 2>/dev/null)

    if [ -z "$ACTUAL" ]; then
        echo "  ⚠️  $PARAM_NAME: 无法读取（可能使用默认值）"
        return 0
    fi

    if [ "$ACTUAL" = "$EXPECTED" ]; then
        echo "  ✅ $PARAM_NAME: $ACTUAL (正确)"
        PASS=$((PASS+1))
        return 0
    else
        echo "  ❌ $PARAM_NAME: $ACTUAL (期望: $EXPECTED)"
        FAIL=$((FAIL+1))
        return 1
    fi
}

# 核心参数验证
echo "【核心参数】"
verify_param "fitness_score_thresh" "$EXPECTED_FITNESS"
verify_param "distance_thresh" "$EXPECTED_DISTANCE"
verify_param "keyframe_delta_trans" "$EXPECTED_KEYFRAME"

echo ""
echo "【约束配置】"
verify_bool_param "enable_floor_detection" "$EXPECTED_FLOOR"

# v4-aggressive特有验证
if [ "$VERSION" = "v4-aggressive" ]; then
    echo ""
    echo "【v4-激进特有参数】"

    FLOOR_KERNEL=$(rosparam get /hdl_graph_slam_nodelet/floor_edge_robust_kernel 2>/dev/null)
    if [ "$FLOOR_KERNEL" = "Huber" ]; then
        echo "  ✅ floor_edge_robust_kernel: Huber (正确)"
        PASS=$((PASS+1))
    else
        echo "  ❌ floor_edge_robust_kernel: $FLOOR_KERNEL (期望: Huber)"
        FAIL=$((FAIL+1))
    fi

    FLOOR_SIZE=$(rosparam get /hdl_graph_slam_nodelet/floor_edge_robust_kernel_size 2>/dev/null)
    if echo "2.0 $FLOOR_SIZE" | awk '{exit !($1 == $2)}'; then
        echo "  ✅ floor_edge_robust_kernel_size: $FLOOR_SIZE (正确)"
        PASS=$((PASS+1))
    else
        echo "  ❌ floor_edge_robust_kernel_size: $FLOOR_SIZE (期望: 2.0)"
        FAIL=$((FAIL+1))
    fi
fi

echo ""
echo "=========================================="
echo "  验证结果"
echo "=========================================="
echo ""
echo "通过: $PASS 项"
echo "失败: $FAIL 项"
echo ""

if [ $FAIL -eq 0 ]; then
    echo "✅ 所有参数验证通过！"
    echo ""
    echo "系统已正确配置为 $VERSION 版本"
    echo "可以开始测试了！"
    exit 0
else
    echo "❌ 发现 $FAIL 个参数不匹配！"
    echo ""
    echo "可能原因："
    echo "  1. 系统未重启（参数使用旧值）"
    echo "  2. launch文件编辑错误"
    echo "  3. ROS参数服务器缓存"
    echo ""
    echo "建议操作："
    echo "  1. 停止系统: ./stop_full_slam.sh no"
    echo "  2. 检查launch文件是否正确修改"
    echo "  3. 重启系统: ./start_full_slam.sh indoor"
    echo "  4. 重新验证: ./verify_params.sh $VERSION"
    exit 1
fi
