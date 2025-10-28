# g2o_viewer 安装总结

**安装日期**: 2025-10-02
**安装时间**: 约10分钟
**安装状态**: ✅ 成功

---

## 📊 安装结果

### ✅ 已成功安装

| 项目 | 状态 | 位置/版本 |
|------|------|----------|
| g2o_viewer | ✅ 已安装 | /usr/local/bin/g2o_viewer |
| g2o库文件 | ✅ 已安装 | /usr/local/lib/libg2o_*.so |
| g2o头文件 | ✅ 已安装 | /usr/local/include/g2o/ |
| QGLViewer依赖 | ✅ 已安装 | libqglviewer-dev-qt5 2.6.3 |
| g2o版本 | ✅ 稳定版 | 20230223_git |

### 安装文件清单

```bash
# 可执行文件
/usr/local/bin/g2o_viewer           # 主可视化工具
/usr/local/bin/g2o                  # g2o命令行工具
/usr/local/bin/g2o_hierarchical     # 层次优化工具
/usr/local/bin/g2o_simulator2d      # 2D仿真器
/usr/local/bin/g2o_simulator3d      # 3D仿真器

# 库文件（部分）
/usr/local/lib/libg2o_core.so
/usr/local/lib/libg2o_types_slam2d.so
/usr/local/lib/libg2o_types_slam3d.so
/usr/local/lib/libg2o_solver_cholmod.so
/usr/local/lib/libg2o_viewer.so
... (共30+个库文件)

# 头文件
/usr/local/include/g2o/core/
/usr/local/include/g2o/types/
/usr/local/include/g2o/solvers/
...
```

---

## 🔧 验证命令

```bash
# 检查安装
which g2o_viewer
# 输出: /usr/local/bin/g2o_viewer

# 查看文件信息
ls -lh /usr/local/bin/g2o_viewer
# 输出: -rwxr-xr-x 1 root root 19K 10月  2 22:15 /usr/local/bin/g2o_viewer

# 检查动态链接库
ldd /usr/local/bin/g2o_viewer | grep -E "(libg2o|QGL)"
# 应该看到g2o和QGLViewer库被正确链接
```

---

## 📖 使用方法

### 基本用法

```bash
# 1. 查看pose graph
g2o_viewer /path/to/graph.g2o

# 2. 查看项目地图
g2o_viewer ~/data_sda/project_slam/maps/map_name/graph.g2o

# 3. 使用测试文件
g2o_viewer /tmp/test_graph.g2o
```

### GUI操作

**鼠标操作**:
- 左键拖动: 旋转视角
- 滚轮: 缩放
- 右键拖动: 平移
- 双击顶点: 选中

**键盘快捷键**:
- `Ctrl+O`: 打开文件
- `Ctrl+S`: 保存
- `O`: 执行一次优化迭代
- `Shift+O`: 执行多次优化
- `Ctrl+Q`: 退出
- `H`: 显示帮助
- `Space`: 切换相机模式

**菜单功能**:
- File → Open: 打开g2o文件
- File → Save: 保存优化后的图
- Optimize → Do Iteration: 单次优化
- View → Reset Camera: 重置视角
- View → Show Edges: 显示/隐藏边

---

## 🎯 实际应用场景

### 场景1: 查看建图结果

```bash
# 1. 完成建图后导出graph
rosservice call /hdl_graph_slam/dump "destination: '~/maps/test1'"

# 2. 可视化查看
g2o_viewer ~/maps/test1/graph.g2o

# 3. 检查轨迹和回环
# - 顶点: 机器人位姿
# - 红色边: 里程计约束
# - 绿色边: 回环约束
```

### 场景2: 对比优化前后

```bash
# 修正回环后对比
g2o_viewer ~/maps/before_fix/graph.g2o &
g2o_viewer ~/maps/after_fix/graph.g2o &

# 观察顶点位置变化
# 评估修正效果
```

### 场景3: 手动优化调试

```bash
# 1. 打开地图
g2o_viewer ~/maps/test/graph.g2o

# 2. 在GUI中按 'O' 键执行优化
# 3. 观察chi-squared误差变化
# 4. Ctrl+S保存优化后的结果
```

---

## ⚠️ 使用注意事项

### 1. 显示问题

**SSH连接使用**:
```bash
# 需要X11转发
ssh -X user@host

# 或使用VNC/RDP远程桌面
```

**无头服务器**:
- g2o_viewer需要图形界面
- 可以使用Xvfb虚拟显示
- 或使用命令行工具`g2o`替代

### 2. 性能优化

**大型地图**:
- 顶点数>10000时可能卡顿
- 建议先下采样或分段查看
- 或使用`g2o`命令行工具进行优化

**内存占用**:
- 打开大型图时监控内存
- 必要时关闭边的显示

### 3. 文件兼容性

**支持的格式**:
- `.g2o` - 标准g2o文本格式（推荐）
- `.g2o.gz` - 压缩格式

**不支持的格式**:
- TORO格式需要转换
- 其他SLAM系统的格式需要转换脚本

---

## 🔍 故障排查

### 问题1: g2o_viewer找不到

```bash
# 检查PATH
echo $PATH | grep /usr/local/bin

# 如果不在PATH中，临时添加
export PATH=/usr/local/bin:$PATH

# 永久添加到~/.bashrc
echo 'export PATH=/usr/local/bin:$PATH' >> ~/.bashrc
source ~/.bashrc
```

### 问题2: 库文件找不到

```bash
# 查看依赖
ldd /usr/local/bin/g2o_viewer

# 如果显示"not found"，更新库缓存
sudo ldconfig

# 检查库路径配置
cat /etc/ld.so.conf.d/*.conf | grep /usr/local/lib

# 如果没有，添加
echo "/usr/local/lib" | sudo tee /etc/ld.so.conf.d/local.conf
sudo ldconfig
```

### 问题3: Qt库冲突

```bash
# 如果在Conda环境中遇到问题
conda deactivate

# 或设置Qt插件路径
export QT_QPA_PLATFORM_PLUGIN_PATH=/usr/lib/x86_64-linux-gnu/qt5/plugins

# 运行g2o_viewer
g2o_viewer file.g2o
```

### 问题4: 显示"cannot open display"

```bash
# 检查DISPLAY环境变量
echo $DISPLAY

# SSH时启用X11转发
ssh -X user@host

# 测试X11是否工作
xeyes  # 应该显示一个眼睛图标
```

---

## 📚 相关文档

- **loop_closure_analysis.md** - 回环闭合和地图处理完整指南
- **Guide.md** - 项目文档导航
- **SCRIPTS_USAGE_GUIDE.md** - 地图导出脚本使用

---

## 🌐 参考资源

- g2o官方仓库: https://github.com/RainerKuemmerle/g2o
- g2o文档: https://github.com/RainerKuemmerle/g2o/wiki
- QGLViewer文档: http://libqglviewer.com/

---

## 🔄 卸载方法

如需卸载g2o_viewer:

```bash
# 方法1: 使用make卸载
cd /home/fuxin/slam_ws/src/g2o/build
sudo make uninstall

# 方法2: 手动删除
sudo rm -rf /usr/local/bin/g2o*
sudo rm -rf /usr/local/lib/libg2o*
sudo rm -rf /usr/local/include/g2o
sudo ldconfig
```

---

## 💡 Insight ─────────────────────────────────────

### g2o_viewer的设计理念：

**1. 交互式优化**
- 实时观察优化过程
- 逐步迭代，直观理解图优化原理
- 适合教学和调试

**2. 轻量级可视化**
- 专注于拓扑结构
- 不渲染点云（用pcl_viewer或RViz）
- 适合大规模轨迹可视化

**3. 调试工具定位**
- 不是生产环境的主要工具
- 主要用于开发和问题诊断
- 与RViz等工具互补

**─────────────────────────────────────────────────**

---

**安装完成时间**: 2025-10-02 22:15
**总耗时**: ~10分钟
**状态**: ✅ 可以正常使用

**下一步**:
1. 进行SLAM建图生成实际的graph.g2o
2. 使用g2o_viewer查看和优化
3. 结合loop_closure_analysis.md中的脚本进行地图处理
