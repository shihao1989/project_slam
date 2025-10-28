#!/bin/bash
# g2o_viewer安装脚本
# 用途: 编译安装g2o可视化工具，用于查看pose graph

set -e  # 遇到错误立即退出

echo "=========================================="
echo "g2o_viewer 安装脚本"
echo "=========================================="
echo ""

# 检查是否在conda环境中
if [ -n "$CONDA_PREFIX" ]; then
    echo "⚠️  检测到Conda环境: $CONDA_PREFIX"
    echo "建议退出Conda环境后再安装（避免依赖冲突）"
    read -p "是否继续？(y/n): " continue_install
    if [ "$continue_install" != "y" ]; then
        echo "安装取消"
        exit 0
    fi
fi

# 步骤1: 安装依赖
echo ""
echo "步骤1: 安装编译依赖"
echo "--------------------"

sudo apt-get update

# Qt5和QGLViewer是g2o_viewer的必需依赖
REQUIRED_PACKAGES=(
    "libqglviewer-dev-qt5"
    "qtbase5-dev"
    "qt5-qmake"
    "libeigen3-dev"
    "libsuitesparse-dev"
    "cmake"
    "git"
)

for package in "${REQUIRED_PACKAGES[@]}"; do
    if dpkg -l | grep -q "^ii  $package"; then
        echo "✅ $package 已安装"
    else
        echo "📦 正在安装 $package..."
        sudo apt-get install -y $package
    fi
done

echo ""
echo "✅ 依赖安装完成"

# 步骤2: 克隆g2o源码
echo ""
echo "步骤2: 下载g2o源码"
echo "--------------------"

G2O_DIR="$HOME/slam_ws/src/g2o"

if [ -d "$G2O_DIR" ]; then
    echo "⚠️  g2o目录已存在: $G2O_DIR"
    read -p "是否删除并重新下载？(y/n): " redownload
    if [ "$redownload" = "y" ]; then
        rm -rf "$G2O_DIR"
    else
        echo "使用现有g2o目录"
    fi
fi

if [ ! -d "$G2O_DIR" ]; then
    echo "📥 克隆g2o仓库..."
    mkdir -p "$HOME/slam_ws/src"
    cd "$HOME/slam_ws/src"

    # 使用官方仓库
    git clone https://github.com/RainerKuemmerle/g2o.git
    cd g2o

    # 切换到稳定版本（20230223_git是较新的稳定版）
    git checkout 20230223_git

    echo "✅ 源码下载完成"
else
    cd "$G2O_DIR"
fi

# 步骤3: 编译g2o
echo ""
echo "步骤3: 编译g2o"
echo "--------------------"

# 创建build目录
if [ -d "build" ]; then
    echo "清理旧的build目录..."
    rm -rf build
fi

mkdir build
cd build

echo "📝 配置CMake..."

# CMake配置选项
cmake .. \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr/local \
    -DBUILD_WITH_MARCH_NATIVE=OFF \
    -DG2O_BUILD_APPS=ON \
    -DG2O_BUILD_EXAMPLES=OFF \
    -DG2O_USE_OPENGL=ON

echo ""
echo "🔨 开始编译（这可能需要几分钟）..."

# 使用所有CPU核心编译
NPROC=$(nproc)
make -j$NPROC

echo ""
echo "✅ 编译完成"

# 步骤4: 安装
echo ""
echo "步骤4: 安装g2o"
echo "--------------------"

echo "📦 安装到系统目录 (/usr/local)..."
sudo make install

# 更新动态链接库缓存
sudo ldconfig

echo ""
echo "✅ 安装完成"

# 步骤5: 验证安装
echo ""
echo "步骤5: 验证安装"
echo "--------------------"

if command -v g2o_viewer &> /dev/null; then
    echo "✅ g2o_viewer 安装成功！"
    echo ""
    echo "安装位置: $(which g2o_viewer)"
    echo "版本信息:"
    g2o_viewer --help 2>&1 | head -3 || echo "  (g2o_viewer可能不支持--help参数)"
else
    echo "❌ g2o_viewer 未找到"
    echo ""
    echo "可能原因："
    echo "1. /usr/local/bin 不在PATH中"
    echo "2. 安装过程出现错误"
    echo ""
    echo "手动检查："
    echo "  ls -l /usr/local/bin/g2o_viewer"
    exit 1
fi

# 步骤6: 测试g2o_viewer
echo ""
echo "步骤6: 测试g2o_viewer"
echo "--------------------"

# 查找示例g2o文件
EXAMPLE_G2O="$HOME/slam_ws/src/g2o/data/sphere2500.g2o"

if [ -f "$EXAMPLE_G2O" ]; then
    echo "找到示例文件: $EXAMPLE_G2O"
    echo ""
    echo "您可以运行以下命令测试g2o_viewer："
    echo "  g2o_viewer $EXAMPLE_G2O"
    echo ""
    read -p "是否现在打开示例文件测试？(y/n): " test_now
    if [ "$test_now" = "y" ]; then
        echo "启动g2o_viewer..."
        g2o_viewer "$EXAMPLE_G2O" &
        echo ""
        echo "💡 提示："
        echo "  - 鼠标拖动旋转视角"
        echo "  - 滚轮缩放"
        echo "  - 右键菜单有更多选项"
    fi
else
    echo "⚠️  未找到示例文件"
fi

echo ""
echo "=========================================="
echo "🎉 安装完成！"
echo "=========================================="
echo ""
echo "📖 使用说明："
echo ""
echo "1. 查看pose graph:"
echo "   g2o_viewer /path/to/graph.g2o"
echo ""
echo "2. 查看项目地图:"
echo "   g2o_viewer ~/data_sda/project_slam/maps/map_name/graph.g2o"
echo ""
echo "3. 常用快捷键:"
echo "   - 鼠标左键拖动: 旋转视角"
echo "   - 鼠标滚轮: 缩放"
echo "   - 鼠标右键: 平移"
echo "   - Ctrl+O: 打开文件"
echo "   - Ctrl+S: 保存"
echo "   - O: 执行一次优化"
echo "   - Ctrl+Q: 退出"
echo ""
echo "📚 相关文档："
echo "   ~/data_sda/project_slam/loop_closure_analysis.md"
echo ""
