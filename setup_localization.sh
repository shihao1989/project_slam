#!/bin/bash

# FAST-LIO-SAM 定位系统快速部署脚本 (已修复版本)
# 基于 FAST-LIO-LOCALIZATION 技术方案
# 版本: 2.0 (2025-10-24)

echo "=========================================="
echo "  FAST-LIO-SAM 定位系统部署 v2.0"
echo "=========================================="
echo ""

# 检查依赖
check_dependencies() {
    echo "🔍 检查系统依赖..."

    # 检查ROS
    if ! command -v rosversion &> /dev/null; then
        echo "❌ ROS未安装"
        exit 1
    fi

    echo "✅ ROS Noetic: $(rosversion -d)"

    # 检查PCL
    if ! dpkg -l | grep -q ros-noetic-pcl-ros; then
        echo "⚠️  需要安装 ros-noetic-pcl-ros"
        echo "   sudo apt install ros-noetic-pcl-ros"
        return 1
    fi

    echo "✅ PCL-ROS已安装"

    # 检查glog
    if ! ldconfig -p | grep -q libglog; then
        echo "⚠️  需要安装 libgoogle-glog-dev"
        echo "   sudo apt install libgoogle-glog-dev"
        return 1
    fi

    echo "✅ Google Glog已安装"

    # 检查catkin_ws (livox_ros_driver必须存在)
    if [ ! -f "/home/jgc/catkin_ws/devel/setup.bash" ]; then
        echo "❌ catkin_ws不存在或未编译"
        echo "   请先编译catkin_ws (包含livox_ros_driver)"
        return 1
    fi

    echo "✅ catkin_ws环境可用"

    return 0
}

# 创建工作空间
setup_workspace() {
    echo ""
    echo "📁 创建定位工作空间..."

    LOCALIZATION_WS="$HOME/localization_ws"

    if [ -d "$LOCALIZATION_WS" ]; then
        echo "⚠️  工作空间已存在: $LOCALIZATION_WS"
        read -p "是否删除重建? (y/n): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            rm -rf "$LOCALIZATION_WS"
        else
            echo "使用现有工作空间"
            return 0
        fi
    fi

    mkdir -p "$LOCALIZATION_WS/src"
    echo "✅ 工作空间已创建: $LOCALIZATION_WS"
}

# 克隆代码
clone_repository() {
    echo ""
    echo "📥 克隆 FAST-LIO-LOCALIZATION..."

    cd "$LOCALIZATION_WS/src"

    if [ -d "FAST_LIO_LOCALIZATION-ROS-NOETIC" ]; then
        echo "⚠️  代码已存在，跳过克隆"
        return 0
    fi

    git clone https://github.com/davidakhihiero/FAST_LIO_LOCALIZATION-ROS-NOETIC.git

    if [ $? -eq 0 ]; then
        echo "✅ 代码克隆成功"
    else
        echo "❌ 代码克隆失败"
        exit 1
    fi
}

# 初始化子模块
init_submodules() {
    echo ""
    echo "🔧 初始化ikd-Tree子模块..."

    cd "$LOCALIZATION_WS/src/FAST_LIO_LOCALIZATION-ROS-NOETIC"

    # 检查ikd-Tree是否为空
    if [ "$(ls -A include/ikd-Tree 2>/dev/null)" ]; then
        echo "✅ ikd-Tree已存在，跳过"
        return 0
    fi

    # 方法1: 从catkin_ws的FAST-LIO复制（更快）
    if [ -d "/home/jgc/catkin_ws/src/FAST_LIO/include/ikd-Tree" ]; then
        echo "📂 从FAST-LIO复制ikd-Tree..."
        cp -r /home/jgc/catkin_ws/src/FAST_LIO/include/ikd-Tree/* include/ikd-Tree/

        if [ -f "include/ikd-Tree/ikd_Tree.cpp" ]; then
            echo "✅ ikd-Tree复制成功"
            return 0
        fi
    fi

    # 方法2: Git子模块初始化（备用，较慢）
    echo "📥 从GitHub克隆ikd-Tree子模块..."
    git submodule update --init --recursive

    if [ -f "include/ikd-Tree/ikd_Tree.cpp" ]; then
        echo "✅ ikd-Tree克隆成功"
    else
        echo "❌ ikd-Tree初始化失败"
        exit 1
    fi
}

# 修复C++标准
fix_cpp_standard() {
    echo ""
    echo "🔧 修复C++标准为C++17..."

    cd "$LOCALIZATION_WS/src/FAST_LIO_LOCALIZATION-ROS-NOETIC"

    # 检查是否已修复
    if grep -q "std=c++17" CMakeLists.txt; then
        echo "✅ C++17已配置，跳过"
        return 0
    fi

    # 修改CMakeLists.txt
    sed -i 's/std=c++14/std=c++17/g' CMakeLists.txt
    sed -i 's/CMAKE_CXX_STANDARD 14/CMAKE_CXX_STANDARD 17/g' CMakeLists.txt

    echo "✅ CMakeLists.txt已更新为C++17"
}

# 修复模板参数
fix_template_parameter() {
    echo ""
    echo "🔧 修复KD_TREE模板参数..."

    cd "$LOCALIZATION_WS/src/FAST_LIO_LOCALIZATION-ROS-NOETIC"

    # 检查是否已修复
    if grep -q "KD_TREE<PointType> ikdtree;" src/laserMapping.cpp; then
        echo "✅ 模板参数已修复，跳过"
        return 0
    fi

    # 修改laserMapping.cpp
    sed -i 's/KD_TREE ikdtree;/KD_TREE<PointType> ikdtree;/g' src/laserMapping.cpp

    echo "✅ laserMapping.cpp模板参数已修复"
}

# 编译项目
build_project() {
    echo ""
    echo "🔨 编译定位系统..."

    cd "$LOCALIZATION_WS"
    source /opt/ros/noetic/setup.bash

    # Source catkin_ws to find livox_ros_driver
    if [ -f "/home/jgc/catkin_ws/devel/setup.bash" ]; then
        source /home/jgc/catkin_ws/devel/setup.bash
        echo "✅ 已加载 catkin_ws 环境 (livox_ros_driver)"
    fi

    catkin_make

    if [ $? -eq 0 ]; then
        echo "✅ 编译成功"
        source devel/setup.bash
    else
        echo "❌ 编译失败"
        echo "   请查看错误信息并解决依赖问题"
        echo "   日志保存在: /tmp/localization_build.log"
        exit 1
    fi
}

# 准备地图
prepare_map() {
    echo ""
    echo "🗺️  准备定位地图..."

    # 查找最新的FAST-LIO-SAM地图
    LATEST_MAP=$(ls -td /home/jgc/maps/fast_lio_sam_* 2>/dev/null | head -1)

    if [ -z "$LATEST_MAP" ]; then
        echo "❌ 未找到FAST-LIO-SAM地图"
        echo "   请先运行建图系统生成地图"
        exit 1
    fi

    echo "📍 找到最新地图: $LATEST_MAP"

    # 检查地图文件
    MAP_FILE="$LATEST_MAP/sequence/sequence_map.pcd"

    if [ ! -f "$MAP_FILE" ]; then
        echo "❌ 地图文件不存在: $MAP_FILE"
        exit 1
    fi

    # 检查地图大小
    MAP_SIZE=$(du -h "$MAP_FILE" | awk '{print $1}')
    echo "   地图大小: $MAP_SIZE"

    # 创建定位地图目录
    LOC_MAP_DIR="$HOME/maps/localization"
    mkdir -p "$LOC_MAP_DIR"

    # 复制并降采样地图（如果过大）
    LOC_MAP_FILE="$LOC_MAP_DIR/global_map.pcd"

    echo "   处理地图文件..."

    # 检查是否需要降采样
    FILE_SIZE_MB=$(du -m "$MAP_FILE" | awk '{print $1}')

    if [ $FILE_SIZE_MB -gt 50 ]; then
        echo "   地图较大，进行降采样..."

        if command -v pcl_voxel_grid &> /dev/null; then
            pcl_voxel_grid "$MAP_FILE" "$LOC_MAP_FILE" -leaf 0.2,0.2,0.2
            echo "✅ 地图已降采样: $LOC_MAP_FILE"
        else
            echo "⚠️  pcl_voxel_grid未安装，直接复制原始地图"
            cp "$MAP_FILE" "$LOC_MAP_FILE"
        fi
    else
        cp "$MAP_FILE" "$LOC_MAP_FILE"
        echo "✅ 地图已复制: $LOC_MAP_FILE"
    fi

    echo "$LOC_MAP_FILE" > /tmp/localization_map_path.txt
}

# 更新配置
update_config() {
    echo ""
    echo "⚙️  更新配置文件..."

    cd "$LOCALIZATION_WS/src/FAST_LIO_LOCALIZATION-ROS-NOETIC"

    LOC_MAP_FILE=$(cat /tmp/localization_map_path.txt 2>/dev/null)

    if [ -z "$LOC_MAP_FILE" ]; then
        echo "❌ 未找到地图路径"
        return 1
    fi

    # 更新launch文件中的地图路径
    if grep -q "$LOC_MAP_FILE" launch/localization_avia.launch; then
        echo "✅ 配置文件已是最新，跳过"
        return 0
    fi

    # 备份原文件
    cp launch/localization_avia.launch launch/localization_avia.launch.bak

    # 更新地图路径
    sed -i "s|<arg name=\"map\" default=\".*\" />|<arg name=\"map\" default=\"$LOC_MAP_FILE\" />|g" launch/localization_avia.launch

    echo "✅ 配置文件已更新"
}

# 显示下一步
show_next_steps() {
    echo ""
    echo "=========================================="
    echo "  ✅ 定位系统部署完成"
    echo "=========================================="
    echo ""
    echo "📝 下一步操作:"
    echo ""
    echo "1. 启动定位系统:"
    echo "   cd $LOCALIZATION_WS"
    echo "   source /opt/ros/noetic/setup.bash"
    echo "   source /home/jgc/catkin_ws/devel/setup.bash"
    echo "   source devel/setup.bash"
    echo "   roslaunch fast_lio_localization localization_avia.launch"
    echo ""
    echo "2. 监控定位话题:"
    echo "   rostopic hz /Odometry"
    echo "   rostopic echo /localization/pose"
    echo ""
    echo "3. 查看详细文档:"
    echo "   cat /home/jgc/project_slam/LOCALIZATION_DEPLOYMENT_SUMMARY.md"
    echo ""
    echo "4. 进行测试:"
    echo "   - 静态初始化测试（5-10秒静止）"
    echo "   - 短距离测试（50米）"
    echo "   - 长时间测试（2小时）"
    echo ""
    echo "=========================================="
    echo ""
    echo "📊 预期性能:"
    echo "   定位频率: 10-20 Hz"
    echo "   定位精度: < 10cm (室内) / < 30cm (室外)"
    echo "   长时间漂移: < 0.5m / 4小时"
    echo ""
    echo "📚 参考资料:"
    echo "   技术报告: /home/jgc/project_slam/LOCALIZATION_RESEARCH_REPORT.md"
    echo "   部署总结: /home/jgc/project_slam/LOCALIZATION_DEPLOYMENT_SUMMARY.md"
    echo "   行动指南: /home/jgc/project_slam/RESEARCH_ACTION_GUIDE.md"
    echo ""
    echo "=========================================="
}

# 主流程
main() {
    if ! check_dependencies; then
        echo ""
        echo "❌ 依赖检查失败，请先安装缺失的依赖"
        echo ""
        echo "快速安装命令:"
        echo "sudo apt install -y ros-noetic-pcl-ros ros-noetic-tf2-eigen libgoogle-glog-dev"
        exit 1
    fi

    setup_workspace
    clone_repository
    init_submodules
    fix_cpp_standard
    fix_template_parameter
    build_project
    prepare_map
    update_config
    show_next_steps
}

# 运行
main
