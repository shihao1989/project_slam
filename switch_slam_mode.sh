#!/bin/bash

# FAST-LIO-SAM 配置模式切换脚本
# 室内/室外环境参数快速切换

CONFIG_FILE="/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/config.yaml"

show_help() {
    echo "=========================================="
    echo "  FAST-LIO-SAM 配置模式切换"
    echo "=========================================="
    echo ""
    echo "用法: $0 <模式>"
    echo ""
    echo "可用模式:"
    echo "  indoor       室内模式（极严格回环检测）"
    echo "  indoor-hd    室内高密度模式（更多关键帧+更少降采样）"
    echo "  outdoor      室外模式（标准回环检测）"
    echo "  no-loop      禁用回环（纯前端FAST-LIO）"
    echo "  status       显示当前配置"
    echo ""
    echo "示例:"
    echo "  $0 indoor    # 切换到室内模式"
    echo "  $0 indoor-hd # 切换到室内高密度模式"
    echo "  $0 outdoor   # 切换到室外模式"
    echo "  $0 status    # 查看当前配置"
    echo "=========================================="
}

show_status() {
    echo "===== 当前配置 ====="
    echo "关键帧间距:     $(grep 'keyframe_threshold:' "$CONFIG_FILE" | awk '{print $2}')m"
    echo "子图大小:       $(grep 'num_submap_keyframes:' "$CONFIG_FILE" | awk '{print $2}')"
    echo "搜索半径:       $(grep 'loop_detection_radius:' "$CONFIG_FILE" | awk '{print $2}')m"
    echo "时间阈值:       $(grep 'loop_detection_timediff_threshold:' "$CONFIG_FILE" | awk '{print $2}')s"
    echo "ICP分辨率:      $(grep 'icp_voxel_resolution:' "$CONFIG_FILE" | awk '{print $2}')m"
    echo "ICP阈值:        $(grep 'icp_score_threshold:' "$CONFIG_FILE" | awk '{print $2}')"
    echo "保存分辨率:     $(grep 'save_voxel_resolution:' "$CONFIG_FILE" | awk '{print $2}')m"
    echo "===================="
}

backup_config() {
    cp "$CONFIG_FILE" "${CONFIG_FILE}.backup_$(date +%Y%m%d_%H%M%S)"
    echo "✅ 配置已备份"
}

apply_indoor() {
    echo "正在应用室内模式配置..."
    backup_config

    # 室内专用：极严格参数
    sed -i 's/keyframe_threshold: .*/keyframe_threshold: 1.0                   # 室内模式/' "$CONFIG_FILE"
    sed -i 's/num_submap_keyframes: .*/num_submap_keyframes: 3                   # 室内模式/' "$CONFIG_FILE"
    sed -i 's/loop_detection_radius: .*/loop_detection_radius: 10.0               # 室内模式: 小搜索半径/' "$CONFIG_FILE"
    sed -i 's/loop_detection_timediff_threshold: .*/loop_detection_timediff_threshold: 20.0   # 室内模式/' "$CONFIG_FILE"
    sed -i 's/icp_voxel_resolution: .*/icp_voxel_resolution: 0.2                 # 室内模式: 高精度/' "$CONFIG_FILE"
    sed -i 's/icp_score_threshold: .*/icp_score_threshold: 0.2                  # 室内模式: 极严格/' "$CONFIG_FILE"
    sed -i 's/save_voxel_resolution: .*/save_voxel_resolution: 0.3                # 室内模式: 标准密度/' "$CONFIG_FILE"

    echo "✅ 室内模式已应用"
    echo ""
    echo "特点: 极严格回环检测，避免感知混淆"
    echo "  - ICP阈值: 0.2 (仅接受极高质量匹配)"
    echo "  - 搜索半径: 10m (适配小空间)"
    echo "  - 保存分辨率: 0.3m (标准密度)"
    echo ""
    show_status
}

apply_indoor_hd() {
    echo "正在应用室内高密度模式配置..."
    backup_config

    # 室内高密度：极严格回环 + 更密集关键帧 + 更少降采样
    sed -i 's/keyframe_threshold: .*/keyframe_threshold: 0.5                   # 室内高密度: 更密集关键帧/' "$CONFIG_FILE"
    sed -i 's/num_submap_keyframes: .*/num_submap_keyframes: 3                   # 室内高密度/' "$CONFIG_FILE"
    sed -i 's/loop_detection_radius: .*/loop_detection_radius: 10.0               # 室内高密度: 小搜索半径/' "$CONFIG_FILE"
    sed -i 's/loop_detection_timediff_threshold: .*/loop_detection_timediff_threshold: 20.0   # 室内高密度/' "$CONFIG_FILE"
    sed -i 's/icp_voxel_resolution: .*/icp_voxel_resolution: 0.2                 # 室内高密度: 高精度/' "$CONFIG_FILE"
    sed -i 's/icp_score_threshold: .*/icp_score_threshold: 0.2                  # 室内高密度: 极严格/' "$CONFIG_FILE"
    sed -i 's/save_voxel_resolution: .*/save_voxel_resolution: 0.05               # 室内高密度: 6倍密度提升/' "$CONFIG_FILE"

    echo "✅ 室内高密度模式已应用"
    echo ""
    echo "特点: 极高点云密度 + 极严格回环检测"
    echo "  - 关键帧间距: 0.5m (2倍关键帧数)"
    echo "  - 保存分辨率: 0.05m (6倍密度提升)"
    echo "  - ICP阈值: 0.2 (极严格)"
    echo "  ⚠️  注意: 地图文件会非常大 (可能>100MB)"
    echo ""
    show_status
}

apply_outdoor() {
    echo "正在应用室外模式配置..."
    backup_config

    # 室外环境：标准参数
    sed -i 's/keyframe_threshold: .*/keyframe_threshold: 2.0                   # 室外模式/' "$CONFIG_FILE"
    sed -i 's/num_submap_keyframes: .*/num_submap_keyframes: 5                   # 室外模式/' "$CONFIG_FILE"
    sed -i 's/loop_detection_radius: .*/loop_detection_radius: 25.0               # 室外模式: 大搜索半径/' "$CONFIG_FILE"
    sed -i 's/loop_detection_timediff_threshold: .*/loop_detection_timediff_threshold: 30.0   # 室外模式/' "$CONFIG_FILE"
    sed -i 's/icp_voxel_resolution: .*/icp_voxel_resolution: 0.3                 # 室外模式/' "$CONFIG_FILE"
    sed -i 's/icp_score_threshold: .*/icp_score_threshold: 0.8                  # 室外模式: 宽松/' "$CONFIG_FILE"

    echo "✅ 室外模式已应用"
    echo ""
    echo "特点: 标准回环检测，适配大场景"
    echo "  - ICP阈值: 0.8 (适合特征丰富环境)"
    echo "  - 搜索半径: 25m (大范围回环)"
    echo ""
    show_status
}

apply_noloop() {
    echo "正在应用无回环模式（纯前端）..."
    backup_config

    # 禁用回环：极小搜索半径
    sed -i 's/loop_detection_radius: .*/loop_detection_radius: 0.1               # 禁用回环/' "$CONFIG_FILE"
    sed -i 's/icp_score_threshold: .*/icp_score_threshold: 0.01                 # 禁用回环/' "$CONFIG_FILE"

    echo "✅ 无回环模式已应用"
    echo ""
    echo "特点: 完全依赖FAST-LIO前端里程计"
    echo "  - 无后端优化"
    echo "  - 适合短时间测试/前端性能评估"
    echo ""
    show_status
}

# 主逻辑
case "$1" in
    indoor)
        apply_indoor
        echo ""
        echo "⚠️  请重启系统以应用新配置:"
        echo "    ./stop_fast_lio_sam.sh no"
        echo "    ./start_fast_lio_sam.sh"
        ;;
    indoor-hd)
        apply_indoor_hd
        echo ""
        echo "⚠️  请重启系统以应用新配置:"
        echo "    ./stop_fast_lio_sam.sh no"
        echo "    ./start_fast_lio_sam.sh"
        ;;
    outdoor)
        apply_outdoor
        echo ""
        echo "⚠️  请重启系统以应用新配置:"
        echo "    ./stop_fast_lio_sam.sh no"
        echo "    ./start_fast_lio_sam.sh"
        ;;
    no-loop)
        apply_noloop
        echo ""
        echo "⚠️  请重启系统以应用新配置:"
        echo "    ./stop_fast_lio_sam.sh no"
        echo "    ./start_fast_lio_sam.sh"
        ;;
    status)
        show_status
        ;;
    *)
        show_help
        exit 1
        ;;
esac
