#!/bin/bash

# FAST-LIO-SAM 地图查看工具
# 提供多种方式查看保存的地图

show_help() {
    echo "=========================================="
    echo "  FAST-LIO-SAM 地图查看工具"
    echo "=========================================="
    echo ""
    echo "用法: $0 <方法> [地图路径]"
    echo ""
    echo "查看方法:"
    echo "  pcl          使用 pcl_viewer 查看合并地图"
    echo "  cloudcompare 使用 CloudCompare 查看（更强大）"
    echo "  rviz         使用 RViz 查看 bag 文件"
    echo "  poses        查看轨迹位姿数据"
    echo "  stats        显示地图统计信息"
    echo "  list         列出所有保存的地图"
    echo ""
    echo "示例:"
    echo "  $0 list                                    # 列出所有地图"
    echo "  $0 pcl /path/to/map                        # 用 pcl_viewer 查看"
    echo "  $0 stats /path/to/map                      # 显示地图统计"
    echo ""
    echo "快捷方式（查看最新地图）:"
    echo "  $0 pcl latest                              # 查看最新地图"
    echo "=========================================="
}

get_latest_map() {
    ls -td /home/jgc/maps/fast_lio_sam_* 2>/dev/null | head -1
}

list_maps() {
    echo "===== 已保存的地图 ====="
    for map_dir in $(ls -td /home/jgc/maps/fast_lio_sam_* 2>/dev/null); do
        if [ -d "$map_dir" ]; then
            map_name=$(basename "$map_dir")
            map_size=$(du -sh "$map_dir" 2>/dev/null | awk '{print $1}')
            num_scans=$(ls "$map_dir"/sequence/scans/*.pcd 2>/dev/null | wc -l)
            echo ""
            echo "📁 $map_name"
            echo "   大小: $map_size"
            echo "   关键帧数: $num_scans"
            echo "   路径: $map_dir"
        fi
    done
    echo ""
    echo "======================"
}

view_with_pcl() {
    map_path="$1"

    if [ ! -d "$map_path" ]; then
        echo "❌ 地图路径不存在: $map_path"
        exit 1
    fi

    map_file="$map_path/sequence/sequence_map.pcd"

    if [ ! -f "$map_file" ]; then
        echo "❌ 地图文件不存在: $map_file"
        exit 1
    fi

    echo "正在使用 pcl_viewer 打开地图..."
    echo "文件: $map_file"
    echo ""
    echo "PCL Viewer 操作提示:"
    echo "  - 鼠标拖动: 旋转视角"
    echo "  - 滚轮: 缩放"
    echo "  - g: 显示坐标系"
    echo "  - +/-: 调整点大小"
    echo "  - r: 重置视角"
    echo "  - q: 退出"
    echo ""

    pcl_viewer "$map_file"
}

view_with_cloudcompare() {
    map_path="$1"

    if [ ! -d "$map_path" ]; then
        echo "❌ 地图路径不存在: $map_path"
        exit 1
    fi

    map_file="$map_path/sequence/sequence_map.pcd"

    if [ ! -f "$map_file" ]; then
        echo "❌ 地图文件不存在: $map_file"
        exit 1
    fi

    if ! command -v cloudcompare.CloudCompare &> /dev/null; then
        echo "❌ CloudCompare 未安装"
        echo "安装命令: sudo snap install cloudcompare"
        exit 1
    fi

    echo "正在使用 CloudCompare 打开地图..."
    cloudcompare.CloudCompare "$map_file" &
}

view_with_rviz() {
    map_path="$1"

    if [ ! -d "$map_path" ]; then
        echo "❌ 地图路径不存在: $map_path"
        exit 1
    fi

    bag_file="$map_path/sequence/result.bag"

    if [ ! -f "$bag_file" ]; then
        echo "❌ Bag 文件不存在: $bag_file"
        exit 1
    fi

    echo "正在启动 RViz 播放 bag 文件..."
    echo ""
    echo "步骤:"
    echo "1. RViz 将在后台启动"
    echo "2. 在新终端运行: rosbag play $bag_file"
    echo "3. 在 RViz 中添加 PointCloud2 显示"
    echo ""

    # 启动 ROS Master（如果未运行）
    if ! pgrep -x "rosmaster" > /dev/null; then
        echo "启动 ROS Master..."
        roscore &
        sleep 2
    fi

    # 启动 RViz
    rviz &

    echo ""
    echo "等待 RViz 启动后，在新终端运行:"
    echo "  rosbag play $bag_file"
}

show_poses() {
    map_path="$1"

    if [ ! -d "$map_path" ]; then
        echo "❌ 地图路径不存在: $map_path"
        exit 1
    fi

    poses_file="$map_path/sequence/poses_tum.txt"

    if [ ! -f "$poses_file" ]; then
        echo "❌ 位姿文件不存在: $poses_file"
        exit 1
    fi

    echo "===== 轨迹位姿数据 (TUM 格式) ====="
    echo "文件: $poses_file"
    echo ""
    echo "格式: timestamp x y z qx qy qz qw"
    echo ""
    echo "前10个位姿:"
    head -11 "$poses_file"
    echo ""
    echo "..."
    echo ""
    echo "后3个位姿:"
    tail -3 "$poses_file"
    echo ""

    # 统计信息
    num_poses=$(grep -v '^#' "$poses_file" | wc -l)
    echo "===== 统计信息 ====="
    echo "位姿总数: $num_poses"

    # 计算轨迹长度（简单估计）
    if command -v python3 &> /dev/null; then
        trajectory_length=$(python3 -c "
import sys
data = []
with open('$poses_file', 'r') as f:
    for line in f:
        if line.startswith('#'):
            continue
        parts = line.strip().split()
        if len(parts) >= 4:
            data.append([float(parts[1]), float(parts[2]), float(parts[3])])

if len(data) > 1:
    total_dist = 0
    for i in range(1, len(data)):
        dx = data[i][0] - data[i-1][0]
        dy = data[i][1] - data[i-1][1]
        dz = data[i][2] - data[i-1][2]
        total_dist += (dx**2 + dy**2 + dz**2)**0.5
    print(f'{total_dist:.2f}')
" 2>/dev/null)

        if [ -n "$trajectory_length" ]; then
            echo "轨迹总长度: ~${trajectory_length}m"
        fi

        # 计算边界框
        bbox=$(python3 -c "
import sys
data = []
with open('$poses_file', 'r') as f:
    for line in f:
        if line.startswith('#'):
            continue
        parts = line.strip().split()
        if len(parts) >= 4:
            data.append([float(parts[1]), float(parts[2]), float(parts[3])])

if data:
    xs = [p[0] for p in data]
    ys = [p[1] for p in data]
    zs = [p[2] for p in data]
    print(f'X: [{min(xs):.2f}, {max(xs):.2f}] ({max(xs)-min(xs):.2f}m)')
    print(f'Y: [{min(ys):.2f}, {max(ys):.2f}] ({max(ys)-min(ys):.2f}m)')
    print(f'Z: [{min(zs):.2f}, {max(zs):.2f}] ({max(zs)-min(zs):.2f}m)')
" 2>/dev/null)

        if [ -n "$bbox" ]; then
            echo "边界框:"
            echo "$bbox"
        fi
    fi

    echo ""
    echo "KITTI 格式位姿: $map_path/sequence/poses_kitti.txt"
    echo "====================="
}

show_stats() {
    map_path="$1"

    if [ ! -d "$map_path" ]; then
        echo "❌ 地图路径不存在: $map_path"
        exit 1
    fi

    echo "===== 地图统计信息 ====="
    echo "地图路径: $map_path"
    echo ""

    # 文件大小
    map_size=$(du -sh "$map_path" 2>/dev/null | awk '{print $1}')
    echo "总大小: $map_size"

    # 关键帧数量
    num_scans=$(ls "$map_path"/sequence/scans/*.pcd 2>/dev/null | wc -l)
    echo "关键帧数: $num_scans"

    # 合并地图大小
    if [ -f "$map_path/sequence/sequence_map.pcd" ]; then
        merged_size=$(du -sh "$map_path/sequence/sequence_map.pcd" | awk '{print $1}')
        echo "合并地图: $merged_size"
    fi

    # Bag 文件大小
    if [ -f "$map_path/sequence/result.bag" ]; then
        bag_size=$(du -sh "$map_path/sequence/result.bag" | awk '{print $1}')
        echo "Bag 文件: $bag_size"
    fi

    echo ""

    # 位姿统计
    show_poses "$map_path"
}

# 主逻辑
method="$1"
map_path="$2"

case "$method" in
    list)
        list_maps
        ;;
    pcl|cloudcompare|rviz|poses|stats)
        # 处理 "latest" 关键字
        if [ "$map_path" = "latest" ] || [ -z "$map_path" ]; then
            map_path=$(get_latest_map)
            if [ -z "$map_path" ]; then
                echo "❌ 没有找到任何地图"
                exit 1
            fi
            echo "使用最新地图: $map_path"
            echo ""
        fi

        case "$method" in
            pcl)
                view_with_pcl "$map_path"
                ;;
            cloudcompare)
                view_with_cloudcompare "$map_path"
                ;;
            rviz)
                view_with_rviz "$map_path"
                ;;
            poses)
                show_poses "$map_path"
                ;;
            stats)
                show_stats "$map_path"
                ;;
        esac
        ;;
    *)
        show_help
        ;;
esac
