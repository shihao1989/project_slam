# Week 2-3 剩余任务规划与执行指南

**创建日期**: 2025-10-03
**项目阶段**: Week 2-3 后端优化集成
**目标**: 完成里程碑1 - SLAM系统验收

---

## 📊 当前完成状态

### ✅ 已完成任务

| Day | 任务 | 完成日期 | 成果 |
|-----|------|---------|------|
| **Day 1** | 环境配置与依赖解决 | 2025-10-02 | ✅ Ceres升级、CMake修复、lidar_imu_init编译成功 |
| **Day 3-4** | hdl_graph_slam编译与集成 | 2025-10-02 | ✅ 4个nodelets编译、室内外配置、TF坐标系修复、集成测试通过 |
| **额外** | g2o_viewer可视化工具安装 | 2025-10-03 | ✅ 从源码编译安装完成，可用于pose graph可视化 |

**Week 2 完成度**: **60%** (3/5天)

---

## 🔄 剩余任务清单

### Day 2: LiDAR-IMU 外参校准 (可选) ⭐⭐

**任务目标**:
- 使用已编译的LiDAR_IMU_Init进行外参标定
- 更新FAST-LIO配置中的外参矩阵
- 验证标定后的建图精度提升

**工作内容**:
```bash
[ ] 1. 准备标定数据
    - 机器人放置在开阔平坦区域
    - 录制rosbag: 静止30s + 绕不同轴旋转 + 静止30s

[ ] 2. 运行标定程序
    cd ~/slam_ws
    source devel/setup.bash
    roslaunch lidar_imu_init xxx.launch  # 需要确认具体launch文件

[ ] 3. 分析标定结果
    - 检查外参矩阵的平移和旋转
    - 查看协方差矩阵是否收敛
    - 对比Livox官方默认外参

[ ] 4. 更新配置
    # 编辑 FAST-LIO配置文件
    vim ~/catkin_ws/src/FAST_LIO/config/avia.yaml
    # 修改 extrinsic_T_L_I 参数

[ ] 5. 验证效果
    - 重新建图对比
    - 检查轨迹平滑度
    - 评估地图一致性
```

**预计时间**: 4-6小时
**优先级**: 中等（可以跳过，使用Livox官方默认外参）
**依赖**: 需要现场移动机器人

---

### Day 5: 回环检测测试与验证 ⭐⭐⭐ (重点任务)

**任务目标**:
- 验证hdl_graph_slam回环检测功能
- 测试全局一致性优化效果
- 调优回环检测参数

**工作内容**:

#### 步骤1: 录制回环轨迹数据
```bash
[ ] 1.1 室内小场景测试
    # 启动系统
    cd /home/fuxin/data_sda/project_slam
    ./start_full_slam.sh indoor

    # 验证启动
    ./check_slam_status.sh

    # 移动机器人
    # - 走一个小圆圈或方形轨迹
    # - 确保累积距离 > 20m (触发回环检测)
    # - 回到起点附近 (距离 < 10m)

    # 停止并保存
    ./stop_full_slam.sh yes

[ ] 1.2 室内大场景测试
    # 走廊 + 多个房间
    # 累积距离 > 100m
    # 多次经过相同位置
```

#### 步骤2: 实时监控回环检测
```bash
[ ] 2.1 查看回环边可视化
    # 新终端
    rostopic echo /hdl_graph_slam/markers

    # 或在RViz中添加Marker显示
    # Topic: /hdl_graph_slam/markers
    # 绿色边 = 回环约束

[ ] 2.2 查看关键帧统计
    tail -f /tmp/hdl_graph_slam.log | grep -E "keyframe|loop"

[ ] 2.3 监控地图生成
    ./check_map_generation.sh
```

#### 步骤3: 使用g2o_viewer分析
```bash
[ ] 3.1 查看pose graph结构
    LATEST_MAP=$(ls -td ~/data_sda/project_slam/maps/*/ | head -1)
    g2o_viewer "${LATEST_MAP}graph.g2o"

    # 检查点:
    # - 顶点数量 (关键帧数)
    # - 边的类型和分布
    # - 红色边: 里程计约束
    # - 绿色边: 回环约束

[ ] 3.2 检查回环质量
    python3 fix_loop_closure.py list "${LATEST_MAP}graph.g2o" --loops-only

    # 分析:
    # - 回环数量是否合理
    # - 回环边的置信度 (信息矩阵)
    # - 是否有明显的误匹配

[ ] 3.3 手动优化测试
    # 在g2o_viewer GUI中按 'O' 键执行优化
    # 观察:
    # - chi-squared误差变化
    # - 顶点位置调整
    # - 地图一致性改善
```

#### 步骤4: 参数调优 (如果回环效果不佳)
```bash
[ ] 4.1 编辑配置文件
    vim ~/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch

[ ] 4.2 调整回环检测参数
    <!-- 如果回环太多/误匹配 -->
    <param name="fitness_score_thresh" value="1.0" />  <!-- 从2.0降低，更严格 -->
    <param name="min_edge_interval" value="10.0" />    <!-- 从5.0增大，减少频率 -->

    <!-- 如果回环太少 -->
    <param name="distance_thresh" value="15.0" />      <!-- 从10.0增大，扩大搜索 -->
    <param name="accum_distance_thresh" value="15.0" /> <!-- 从20.0降低，更早触发 -->

[ ] 4.3 重新测试
    ./start_full_slam.sh indoor
    # 重复步骤1-3
```

#### 步骤5: 创建测试报告
```bash
[ ] 5.1 记录测试数据
    - 测试场景描述
    - 轨迹长度和关键帧数
    - 回环检测次数和成功率
    - 优化前后的轨迹误差

[ ] 5.2 截图和记录
    - g2o_viewer中的pose graph截图
    - RViz中的地图和轨迹截图
    - 参数配置文件

[ ] 5.3 创建总结文档
    # 保存为 week2_day5_loop_detection_test.md
```

**预计时间**: 6-8小时
**优先级**: **高** ⭐⭐⭐ (里程碑1的关键验收标准)
**依赖**: 需要现场移动机器人，建议有RViz可视化环境

---

### Week 3 任务

#### Day 10-12: 回环检测深度测试 ⭐⭐⭐

**任务目标**:
- 不同场景下的回环测试(室内/室外/混合)
- 性能基准测试和参数最终调优
- 验证里程碑1交付标准

**工作内容**:
```bash
[ ] 测试1: 小房间多圈回环 (室内密集场景)
    场景: 小会议室或实验室
    轨迹: 连续走10圈
    验证:
    - 累积漂移 < 0.5m
    - 每圈都能检测到回环
    - 地图无明显重影

[ ] 测试2: 大型室内环境 (走廊+房间)
    场景: 办公楼层或大厅
    轨迹: 走廊往返 + 进出多个房间
    验证:
    - 回环在不同位置触发
    - 全局一致性优化效果
    - 地图拼接质量

[ ] 测试3: 室外开放场景 (>500m轨迹)
    场景: 园区道路或停车场
    轨迹: 大范围往返，总长度 > 500m
    验证:
    - 长距离建图漂移 < 1m (里程碑1标准)
    - 回环闭合成功率 > 90%
    - 使用室外参数配置

[ ] 记录各场景的性能数据
    - 关键帧生成频率
    - 回环检测触发频率
    - 图优化耗时
    - CPU和内存占用
    - 地图文件大小

[ ] 创建性能基准报告
    文件: week3_day10-12_performance_benchmark.md
    内容:
    - 各场景测试数据对比表
    - 参数配置推荐
    - 性能瓶颈分析
    - 优化建议
```

**预计时间**: 3天
**优先级**: 高
**依赖**: 需要访问不同类型的测试场地

---

#### Day 13-14: 地图保存和加载流程 ⭐⭐

**任务目标**:
- 完善地图导出、加载、合并工作流
- 测试多次建图的地图合并

**工作内容**:

##### 第1部分: 地图导出测试
```bash
[ ] 1.1 测试DumpGraph服务
    # 启动SLAM系统并建图
    ./start_full_slam.sh indoor

    # 导出graph.g2o和关键帧数据
    rosservice call /hdl_graph_slam/dump "destination: '~/maps/test_dump'"

    # 验证导出内容
    ls -lh ~/maps/test_dump/
    # 应包含:
    # - graph.g2o (pose graph)
    # - graph.g2o.kernels (robust kernels)
    # - 000000/, 000001/, ... (关键帧目录)
    #   - data (关键帧元数据)
    #   - cloud.pcd (点云)

[ ] 1.2 测试SaveMap服务
    # 导出融合后的全局地图点云
    rosservice call /hdl_graph_slam/save_map \
        "utm: false
         resolution: 0.1
         destination: '~/maps/test_map.pcd'"

    # 验证地图点云
    pcl_viewer ~/maps/test_map.pcd

[ ] 1.3 测试stop_full_slam.sh的保存功能
    ./stop_full_slam.sh yes

    # 检查自动保存的地图
    ls -lhd ~/data_sda/project_slam/maps/*/
```

##### 第2部分: 地图加载测试
```bash
[ ] 2.1 测试LoadGraph服务
    # 重启系统
    ./start_full_slam.sh indoor

    # 加载之前保存的图
    rosservice call /hdl_graph_slam/load "path: '~/maps/test_dump'"

    # 验证加载
    rostopic echo /hdl_graph_slam/map_points -n 1

    # 继续建图
    # 移动机器人，观察是否能在已有地图上继续添加关键帧

[ ] 2.2 测试继续建图功能
    # 加载地图后移动机器人
    # 验证:
    # - 新关键帧正确添加
    # - 与已有地图对齐
    # - 回环检测包含新旧关键帧
```

##### 第3部分: 地图合并测试
```bash
[ ] 3.1 创建两个独立地图
    # Map A: 区域A (如走廊左侧)
    ./start_full_slam.sh indoor
    # ... 建图 ...
    ./stop_full_slam.sh yes
    # 保存为 maps/area_A

    # Map B: 区域B (如走廊右侧)
    ./start_full_slam.sh indoor
    # ... 建图 ...
    ./stop_full_slam.sh yes
    # 保存为 maps/area_B

[ ] 3.2 识别重叠关键帧
    # 使用g2o_viewer查看两个地图
    g2o_viewer ~/data_sda/project_slam/maps/area_A/graph.g2o &
    g2o_viewer ~/data_sda/project_slam/maps/area_B/graph.g2o &

    # 找到重叠位置的关键帧ID
    # 例如: area_A的关键帧50 和 area_B的关键帧10 在同一走廊位置

[ ] 3.3 执行地图合并
    cd ~/data_sda/project_slam
    python3 merge_maps.py

    # 根据提示输入:
    # - Map A 目录: maps/area_A
    # - Map B 目录: maps/area_B
    # - 输出目录: maps/merged_AB
    # - 重叠关键帧A ID: 50
    # - 重叠关键帧B ID: 10
    # - 相对变换 (或让程序自动计算)

[ ] 3.4 验证合并结果
    # 可视化合并后的pose graph
    g2o_viewer ~/data_sda/project_slam/maps/merged_AB/graph.g2o

    # 检查:
    # - 顶点ID是否连续
    # - 是否有新的回环边连接两个地图
    # - 地图是否对齐

[ ] 3.5 重新优化合并后的地图
    # 加载合并后的地图
    ./start_full_slam.sh indoor
    rosservice call /hdl_graph_slam/load "path: '~/data_sda/project_slam/maps/merged_AB'"

    # 等待优化完成
    sleep 15

    # 保存优化后的地图
    rosservice call /hdl_graph_slam/dump "destination: '~/maps/merged_AB_optimized'"
```

##### 第4部分: 回环修正工具测试
```bash
[ ] 4.1 列出所有回环边
    python3 fix_loop_closure.py list maps/area_A/graph.g2o --loops-only

    # 输出示例:
    # EDGE_SE3:QUAT 15 78 dx dy dz qx qy qz qw [...]
    # EDGE_SE3:QUAT 32 95 dx dy dz qx qy qz qw [...]

[ ] 4.2 删除错误回环
    # 如果发现关键帧25-180的回环是误匹配
    python3 fix_loop_closure.py remove \
        maps/area_A/graph.g2o \
        maps/area_A/graph_fixed.g2o \
        --pairs 25-180

    # 可视化对比
    g2o_viewer maps/area_A/graph.g2o &
    g2o_viewer maps/area_A/graph_fixed.g2o &

[ ] 4.3 添加缺失回环
    # 手动添加关键帧15和160之间的回环
    python3 fix_loop_closure.py add \
        maps/area_A/graph.g2o \
        maps/area_A/graph_with_loop.g2o \
        15 160 \
        --transform 0.5 0.3 0.0 0.0 0.0 0.1 0.995

[ ] 4.4 修改回环权重
    # 降低不确定回环的权重
    python3 fix_loop_closure.py modify \
        maps/area_A/graph.g2o \
        maps/area_A/graph_reweighted.g2o \
        --pairs 25-200 \
        --weight 50.0
```

##### 第5部分: 地图质量检查
```bash
[ ] 5.1 运行质量检查脚本
    ./check_map_quality.sh ~/data_sda/project_slam/maps/area_A

    # 检查项:
    # - 顶点/边/回环统计
    # - 数据完整性
    # - 文件大小和结构

[ ] 5.2 创建地图管理SOP
    文件: map_management_sop.md
    内容:
    - 日常建图流程
    - 地图导出标准操作
    - 地图合并步骤
    - 质量检查清单
    - 故障排查指南
```

**预计时间**: 2天
**优先级**: 中等
**依赖**: 需要已有测试地图数据

---

#### Day 15: 性能基准测试与里程碑1验收 ⭐⭐⭐

**任务目标**:
- 完成Week 2-3所有任务的总结
- 通过里程碑1验收标准
- 准备进入Week 4(3D检测模块)

**工作内容**:

##### 第1部分: 系统资源测试
```bash
[ ] 1.1 长时间运行测试
    # 启动系统
    ./start_full_slam.sh indoor

    # 创建监控脚本
    cat > monitor_resources.sh << 'EOF'
#!/bin/bash
while true; do
    echo "=== $(date) ===" >> /tmp/resource_monitor.log
    ps aux | grep -E "fastlio|hdl|livox" | grep -v grep >> /tmp/resource_monitor.log
    free -h >> /tmp/resource_monitor.log
    df -h /home >> /tmp/resource_monitor.log
    echo "" >> /tmp/resource_monitor.log
    sleep 60
done
EOF
    chmod +x monitor_resources.sh
    ./monitor_resources.sh &

    # 运行 > 1小时
    # 期间进行正常建图操作

[ ] 1.2 分析资源占用
    # 查看日志
    cat /tmp/resource_monitor.log

    # 统计平均CPU占用
    # 统计内存使用趋势
    # 检查是否有内存泄漏
    # 检查磁盘空间增长

[ ] 1.3 性能瓶颈分析
    # CPU热点
    # 内存峰值
    # 磁盘I/O
    # 网络带宽
```

##### 第2部分: 里程碑1验收测试
```bash
[ ] 2.1 验收标准1: FAST-LIO + hdl_graph_slam运行稳定
    ✅ 系统持续运行 > 1小时无崩溃
    ✅ 所有节点正常运行
    ✅ 话题数据正常发布
    ✅ 资源占用在合理范围

[ ] 2.2 验收标准2: 回环检测功能验证
    ✅ 回环能够自动触发
    ✅ 回环可视化正常
    ✅ 回环修正工具可用
    ✅ 误检率 < 10%

[ ] 2.3 验收标准3: 地图保存和加载流程
    ✅ DumpGraph服务正常
    ✅ SaveMap服务正常
    ✅ LoadGraph服务正常
    ✅ 地图合并工具可用

[ ] 2.4 验收标准4: 长距离建图 (>500m) 漂移 < 1m
    测试: 室外大范围建图
    测试轨迹: 园区道路 > 500m
    测量方法:
    - 记录起点GPS坐标
    - 记录终点GPS坐标
    - 对比SLAM轨迹的起终点距离
    - 计算漂移误差

    ✅ 漂移 < 1m

[ ] 2.5 验收标准5: 回环闭合成功率 > 90%
    测试: 多次往返轨迹
    计算方法:
    - 总回环触发次数 = N
    - 成功回环次数 (目视检查) = M
    - 成功率 = M / N × 100%

    ✅ 成功率 > 90%

[ ] 2.6 验收标准6: 地图质量目视检查通过
    检查项:
    - 墙壁平直无重影
    - 地面平坦无波动
    - 物体形状正确
    - 全局一致性良好

    ✅ 目视检查通过
```

##### 第3部分: Week 2-3总结报告
```bash
[ ] 3.1 创建总结文档
    文件: week2-3_completion_report.md

    章节:
    - 任务完成情况表
    - 技术要点总结
    - 性能数据统计
    - 遇到的问题和解决方案
    - 里程碑1验收结果
    - 经验教训和最佳实践
    - Week 4准备建议

[ ] 3.2 更新项目文档
    - 更新Guide.md
    - 更新README.md
    - 更新SCRIPTS_USAGE_GUIDE.md
    - 添加新的使用案例

[ ] 3.3 整理演示材料
    准备:
    - 系统架构图
    - 实际运行视频
    - 地图效果截图
    - 性能数据图表
    - 里程碑1验收证明
```

##### 第4部分: Week 4准备
```bash
[ ] 4.1 制定Week 4-6详细计划
    文件: week4-6_openpcdet_plan.md

    内容:
    - 每日任务清单
    - 技术准备要求
    - 风险评估
    - 时间安排

[ ] 4.2 环境准备清单
    [ ] PyTorch 2.1+ 安装验证
    [ ] TensorRT 8.6.1 安装验证
    [ ] CUDA 12.4 工具链验证
    [ ] GPU性能测试
    [ ] 存储空间检查 (模型和数据集需要>100GB)

[ ] 4.3 学习资料准备
    [ ] OpenPCDet官方文档阅读
    [ ] PointPillar论文阅读
    [ ] TensorRT优化指南
    [ ] ROS与深度学习集成案例
```

**预计时间**: 1天
**优先级**: 高
**依赖**: 完成Day 5, 10-14的所有测试

---

## 📅 推荐执行计划

### 方案A: 标准完整路径 (推荐)

```
Week 2剩余:
Day 5 (回环测试)       → 2天  [必需]
Day 2 (LiDAR-IMU校准)  → 1天  [可选]

Week 3:
Day 10-12 (深度测试)   → 3天  [必需]
Day 13-14 (地图管理)   → 2天  [必需]
Day 15 (里程碑验收)    → 1天  [必需]

总计: 8-9天
```

**优点**:
- 全面验证系统功能
- 积累充分的调试经验
- 为Week 4打下坚实基础

**缺点**:
- 需要较长时间
- 需要现场测试环境

---

### 方案B: 快速验证路径

```
Day 5简化版 (基础回环测试)    → 1天
Day 13简化版 (地图保存验证)   → 0.5天
直接开始Week 4环境准备       → 0.5天

总计: 2天
```

**优点**:
- 快速进入下一阶段
- 保留关键验证

**缺点**:
- 测试不充分
- 可能遗留问题
- Week 4集成时可能需要返工

---

### 方案C: 无硬件环境方案

如果当前无法现场移动机器人进行测试：

```
可立即完成:
[ ] Day 13: 地图管理工具验证 (使用已有地图数据)
[ ] 环境准备: Week 4的PyTorch/TensorRT安装
[ ] 文档完善: 更新Guide.md和SOP文档
[ ] 学习准备: OpenPCDet和TensorRT学习

等待硬件:
[ ] Day 5: 回环测试
[ ] Day 10-12: 深度测试
[ ] Day 15: 里程碑验收
```

---

## 🎯 立即可执行的任务

### 选项1: 回环检测测试 (如有硬件)

```bash
cd /home/fuxin/data_sda/project_slam
./start_full_slam.sh indoor
./check_slam_status.sh

# 移动机器人走回环轨迹
# ...

./stop_full_slam.sh yes

# 分析结果
LATEST_MAP=$(ls -td ~/data_sda/project_slam/maps/*/ | head -1)
g2o_viewer "${LATEST_MAP}graph.g2o"
python3 fix_loop_closure.py list "${LATEST_MAP}graph.g2o" --loops-only
```

---

### 选项2: 地图工具验证 (无需硬件)

```bash
cd ~/data_sda/project_slam

# 检查已有地图
ls -lhd ~/data_sda/project_slam/maps/*/

# 如果有地图，测试工具
python3 fix_loop_closure.py list maps/latest/graph.g2o --loops-only
g2o_viewer maps/latest/graph.g2o
```

---

### 选项3: Week 4环境准备 (无需硬件)

```bash
# 检查PyTorch
python3 -c "import torch; print(f'PyTorch {torch.__version__}'); print(f'CUDA available: {torch.cuda.is_available()}')"

# 检查TensorRT
dpkg -l | grep tensorrt

# 检查CUDA
nvcc --version
nvidia-smi

# 检查磁盘空间
df -h /home
```

---

## 📚 相关文档

- **总体规划**: Project-slam-detection.md
- **已完成任务**: week2_day1_summary.md, week2_day3-4_summary.md, week2_day3-4_integration_test_summary.md
- **配置指南**: hdl_graph_slam_indoor_outdoor_config_guide.md
- **脚本使用**: SCRIPTS_USAGE_GUIDE.md
- **回环分析**: loop_closure_analysis.md
- **可视化工具**: g2o_viewer_installation_summary.md
- **项目导航**: Guide.md

---

## ⚠️ 重要提示

### 关于Week 2-3完成度的建议

1. **不要急于跳过验证阶段** - SLAM是整个系统的基础，回环检测和地图一致性问题会影响后续的3D检测和跟踪

2. **里程碑1标准不是摆设** - "长距离建图漂移<1m"和"回环成功率>90%"是保证系统可用性的最低要求

3. **工具链比算法更重要** - 已有的g2o_viewer、地图合并、回环修正工具是Debug和优化的关键，要充分利用

4. **记录测试过程和结果** - 详细的测试记录对后续调试和优化极其重要

5. **参数调优需要耐心** - hdl_graph_slam有很多参数，需要针对实际场景反复测试调整

---

## 📞 需要决策

请选择您希望的执行方案：

**A.** 方案A - 标准完整路径 (8-9天)
**B.** 方案B - 快速验证路径 (2天)
**C.** 方案C - 无硬件环境方案
**D.** 其他自定义安排

确定方案后，我将为您创建详细的每日执行清单和检查点！

---

**文档创建**: 2025-10-03
**最后更新**: 2025-10-03
**版本**: 1.0
**状态**: 待执行
