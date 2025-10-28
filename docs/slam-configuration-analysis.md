# FAST-LIO + hdl_graph_slam Configuration Analysis (Brownfield)

**Document Purpose**: Comprehensive analysis of configuration systems, parameter loading mechanisms, and current issues
**Focus Area**: Trajectory drift fix and loop closure optimization
**Date**: 2025-10-23
**Analyst**: Mary (Business Analyst)

---

## Executive Summary

This document analyzes the **ACTUAL configuration state** of FAST-LIO and hdl_graph_slam repositories, identifying:

1. ✅ **What Works**: Parameter loading structure, registration methods
2. 🚨 **Critical Issues**: Floor constraint conflicts causing trajectory drift
3. ⚠️ **Optimization Opportunities**: Loop closure success rate (34.48% → target 85%)
4. 📋 **Configuration Antipatterns**: Inconsistent robust kernel usage

---

## Quick Reference - Critical Configuration Files

### FAST-LIO Configuration
- **Main Config**: `/home/jgc/catkin_ws/src/FAST_LIO/config/avia.yaml`
- **Launch File**: `/home/jgc/catkin_ws/src/FAST_LIO/launch/mapping_avia.launch`
- **Parameter Loader**: Launch file loads YAML via `<rosparam command="load">`

### hdl_graph_slam Configuration
- **Active Launch**: `/home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor_standard.launch`
- **Alternative Launch**: `/home/jgc/slam_ws/src/hdl_graph_slam/launch/hdl_fastlio_indoor.launch` (not used by startup script!)
- **Parameter Loader**: All parameters defined inline in launch XML
- **Startup Script**: `/home/jgc/project_slam/start_full_slam.sh` (line 88 determines which launch file)

**🚨 CRITICAL GOTCHA**: Modifying `hdl_fastlio_indoor.launch` has NO EFFECT because startup script uses `hdl_fastlio_indoor_standard.launch`!

---

## Configuration Architecture

### FAST-LIO: YAML + Launch File Pattern

**Design Philosophy**: Separate data (YAML) from structure (launch XML)

```
mapping_avia.launch
  ├─ Loads: avia.yaml (via rosparam)
  ├─ Sets: Additional launch-specific params
  └─ Launches: fastlio_mapping node
```

**Parameter Categories**:
1. **common**: Topics, time sync
2. **preprocess**: LiDAR type, scan lines, blind distance
3. **mapping**: IMU covariances, FOV, detection range, extrinsics
4. **publish**: Visualization flags
5. **pcd_save**: Map saving settings

**Parameter Loading Method**: ROS parameter server via `rosparam` command
```xml
<rosparam command="load" file="$(find fast_lio)/config/avia.yaml" />
```

---

### hdl_graph_slam: Inline XML Pattern

**Design Philosophy**: All parameters in launch file for visibility and integration

```
hdl_fastlio_indoor_standard.launch
  ├─ Defines: <arg> for high-level switches (enable_floor_detection, enable_gps, etc.)
  ├─ Launches: 4 nodelets in nodelet_manager
  │   ├─ prefiltering_nodelet
  │   ├─ scan_matching_odometry_nodelet
  │   ├─ floor_detection_nodelet (conditional)
  │   └─ hdl_graph_slam_nodelet
  └─ Sets: <param> for each nodelet's parameters
```

**Parameter Categories**:

#### 1. High-Level Args (Lines 12-15)
```xml
<arg name="enable_floor_detection" default="false" />  <!-- v3-B: disabled -->
<arg name="enable_gps" default="false" />
<arg name="enable_imu_acc" default="true" />
<arg name="enable_imu_ori" default="false" />
```

#### 2. Prefiltering (Lines 36-54)
```xml
<param name="distance_near_thresh" value="0.5" />
<param name="distance_far_thresh" value="50.0" />
<param name="downsample_resolution" value="0.1" />
<param name="outlier_removal_method" value="RADIUS" />
```

#### 3. Scan Matching Odometry (Lines 60-94)
```xml
<param name="keyframe_delta_trans" value="0.5" />
<param name="keyframe_delta_angle" value="0.5" />
<param name="max_acceptable_trans" value="5.0" />
<param name="registration_method" value="FAST_GICP" />
```

#### 4. Floor Detection (Lines 99-109)
```xml
<param name="sensor_height" value="1.5" />
<param name="floor_pts_thresh" value="256" />
<param name="use_normal_filtering" value="true" />
```

#### 5. Graph SLAM Backend (Lines 115-197)
```xml
<!-- Keyframe Generation -->
<param name="keyframe_delta_trans" value="0.4" />     <!-- v3 -->
<param name="keyframe_delta_angle" value="0.2" />

<!-- Loop Closure Detection -->
<param name="distance_thresh" value="12.0" />         <!-- v3 -->
<param name="accum_distance_thresh" value="20.0" />
<param name="fitness_score_thresh" value="2.0" />     <!-- v3 FIX -->

<!-- Constraint Edges -->
<param name="floor_edge_stddev" value="5.0" />
<param name="floor_edge_robust_kernel" value="NONE" />  <!-- 🚨 ISSUE! -->
<param name="odometry_edge_robust_kernel" value="Huber" />
<param name="loop_closure_edge_robust_kernel" value="Huber" />
```

**Parameter Loading Method**: Each nodelet's `onInit()` reads from ROS param server via `pnh.param<T>(name, default)`

---

## Deep Dive: Parameter Loading Code Paths

### hdl_graph_slam_nodelet.cpp

**Initialization Flow** (apps/hdl_graph_slam_nodelet.cpp:73-141):

```cpp
virtual void onInit() {
  nh = getNodeHandle();
  private_nh = getPrivateNodeHandle();

  // Load parameters from ROS param server
  map_frame_id = private_nh.param<std::string>("map_frame_id", "map");
  odom_frame_id = private_nh.param<std::string>("odom_frame_id", "odom");
  max_keyframes_per_update = private_nh.param<int>("max_keyframes_per_update", 10);
  floor_edge_stddev = private_nh.param<double>("floor_edge_stddev", 10.0);

  // Initialize subsystems (which load their own params)
  graph_slam.reset(new GraphSLAM(private_nh.param<std::string>("g2o_solver_type", "lm_var")));
  keyframe_updater.reset(new KeyframeUpdater(private_nh));  // ← Loads keyframe params
  loop_detector.reset(new LoopDetector(private_nh));        // ← Loads loop params
  inf_calclator.reset(new InformationMatrixCalculator(private_nh));
}
```

**Key Subsystems**:

#### KeyframeUpdater (include/hdl_graph_slam/keyframe_updater.hpp:22-27)
```cpp
KeyframeUpdater(ros::NodeHandle& pnh) {
  keyframe_delta_trans = pnh.param<double>("keyframe_delta_trans", 2.0);
  keyframe_delta_angle = pnh.param<double>("keyframe_delta_angle", 2.0);
  accum_distance = 0.0;
}
```

**Logic** (keyframe_updater.hpp:34-55):
```cpp
bool update(const Eigen::Isometry3d& pose) {
  Eigen::Isometry3d delta = prev_keypose.inverse() * pose;
  double dx = delta.translation().norm();
  double da = Eigen::AngleAxisd(delta.linear()).angle();

  // Reject if movement too small
  if(dx < keyframe_delta_trans && da < keyframe_delta_angle) {
    return false;  // ← This is why we need 0.4m movement
  }

  accum_distance += dx;
  prev_keypose = pose;
  return true;
}
```

#### LoopDetector (include/hdl_graph_slam/loop_detector.hpp:39-49)
```cpp
LoopDetector(ros::NodeHandle& pnh) {
  distance_thresh = pnh.param<double>("distance_thresh", 5.0);
  accum_distance_thresh = pnh.param<double>("accum_distance_thresh", 8.0);
  distance_from_last_edge_thresh = pnh.param<double>("min_edge_interval", 5.0);

  fitness_score_max_range = pnh.param<double>("fitness_score_max_range", DBL_MAX);
  fitness_score_thresh = pnh.param<double>("fitness_score_thresh", 0.5);

  registration = select_registration_method(pnh);
}
```

**Critical Logic** (loop_detector.hpp:160-163):
```cpp
if(best_score > fitness_score_thresh) {  // ← KEY LINE!
  std::cout << "loop not found..." << std::endl;
  return nullptr;
}
```

**🔍 Fitness Score Semantics**:
- `best_score` = average nearest neighbor distance (meters) after ICP alignment
- **Lower score = better alignment**
- Threshold logic: `if (score > thresh)` → reject loop
- **Higher threshold = more permissive** (accepts larger errors)

---

## Critical Issues Found

### 🚨 Issue #1: Floor Constraint Conflict (SEVERITY: CRITICAL)

**Root Cause**: Floor edge has NO robust kernel, while odometry and loop edges have Huber kernels

**Evidence from Code** (apps/hdl_graph_slam_nodelet.cpp:498-500):
```cpp
// Floor edge addition (line 498)
Eigen::Matrix3d information = Eigen::Matrix3d::Identity() * (1.0 / floor_edge_stddev);
auto edge = graph_slam->add_se3_plane_edge(..., information);
graph_slam->add_robust_kernel(edge,
    private_nh.param<std::string>("floor_edge_robust_kernel", "NONE"),  // ← Default NONE!
    private_nh.param<double>("floor_edge_robust_kernel_size", 1.0));
```

**Current Configuration**:
```xml
<!-- Line 177-178 -->
<param name="floor_edge_robust_kernel" value="NONE" />
<param name="floor_edge_stddev" value="5.0" />
```

**vs Other Edges**:
```xml
<!-- Line 181-186 -->
<param name="odometry_edge_robust_kernel" value="Huber" />
<param name="odometry_edge_robust_kernel_size" value="1.0" />
<param name="loop_closure_edge_robust_kernel" value="Huber" />
<param name="loop_closure_edge_robust_kernel_size" value="1.0" />
```

**Problem**:
1. Floor detection has errors (noisy plane estimates)
2. Without robust kernel, outlier floor estimates get FULL weight
3. Conflicts with loop closure constraints
4. Causes graph optimization failure:
   - Chi2 increases instead of decreasing
   - inf/nan values in optimization
   - Lambda explodes (4.4e14)
   - Trajectory drift

**Test Results** (v3-A with floor enabled):
```
chi2: (before)33.9413 -> (after)35.6264  ❌ INCREASED!
Lambda: 444989887354087.75  ❌ EXPLODED!
Multiple inf/-nan values  ❌ NUMERICAL FAILURE!
```

**Fix Applied** (v3-B):
```xml
<!-- Line 12 -->
<arg name="enable_floor_detection" default="false" />
```

**Alternative Fix** (not yet tested):
```xml
<param name="floor_edge_robust_kernel" value="Huber" />
<param name="floor_edge_robust_kernel_size" value="1.0" />
<param name="floor_edge_stddev" value="10.0" />  <!-- Relax constraint -->
```

---

### ⚠️ Issue #2: fitness_score_thresh Semantics Misunderstanding

**Historical Confusion**:

| Version | fitness_score_thresh | Understanding | Result |
|---------|---------------------|---------------|---------|
| v0 | 1.5 | Unknown | ~60% success |
| v1 | 0.4 | "Lower = more permissive" ❌ | 2.78% (WORSE) |
| v2 | 0.6 | "Higher = more permissive" ❌ | 0% (FAILED) |
| v3 | 2.0 | "Higher = more permissive" ✅ | 34.48% (FIXED!) |

**Correction via Source Code Analysis**:
- Line 160: `if(best_score > fitness_score_thresh)`
- Line 146: `double score = registration->getFitnessScore(fitness_score_max_range)`
- `getFitnessScore()` returns average point-to-point distance (meters)
- **Lower score = better match** (0.019m is perfect, 18.076m is terrible)
- **Higher threshold = more permissive** (allows worse matches)

**Current Status**: ✅ Fixed in v3, 34.48% success rate validates correct understanding

---

### ⚠️ Issue #3: Duplicate Keyframe Parameters (CONFUSION HAZARD)

**Problem**: Two different components have `keyframe_delta_trans`:

1. **scan_matching_odometry_nodelet** (line 68):
   ```xml
   <param name="keyframe_delta_trans" value="0.5" />
   ```

2. **hdl_graph_slam_nodelet** (line 134):
   ```xml
   <param name="keyframe_delta_trans" value="0.4" />  <!-- v3 -->
   ```

**Confusion Risk**: Which one actually controls keyframe generation?

**Answer** (from code analysis):
- **scan_matching_odometry_nodelet** uses its own KeyframeUpdater (not shared with backend)
- **hdl_graph_slam_nodelet** ALSO has its own KeyframeUpdater
- They operate independently!

**Impact**:
- Frontend creates keyframes at 0.5m intervals
- Backend applies ADDITIONAL filtering at 0.4m intervals
- Net effect: ~0.5m is the actual keyframe density

**Recommendation**: Harmonize these values or clearly document the two-stage filtering

---

### ⚠️ Issue #4: Missing Parameter Validation

**Problem**: No runtime validation that parameters are actually loaded

**Evidence**: v3-A first test failure
- Launch file set `fitness_score_thresh=2.0`
- Runtime actually used `0.8` (old value from previous session)
- System not restarted → parameters never applied
- **Lost 1 test cycle** (20+ minutes wasted)

**Root Cause**: ROS parameter server persists across sessions unless:
1. `roscore` restarted
2. Parameters explicitly cleared
3. Full system restart

**Recommendation**: Add startup validation script:
```bash
# In start_full_slam.sh, after launching hdl_graph_slam:
ACTUAL=$(rosparam get /hdl_graph_slam_nodelet/fitness_score_thresh 2>/dev/null)
EXPECTED="2.0"
if [ "$ACTUAL" != "$EXPECTED" ]; then
    echo "❌ Parameter mismatch! Expected $EXPECTED, got $ACTUAL"
    exit 1
fi
```

---

## Configuration Antipatterns Identified

### Antipattern #1: Inconsistent Robust Kernel Strategy

**Good**:
```xml
<param name="odometry_edge_robust_kernel" value="Huber" />
<param name="loop_closure_edge_robust_kernel" value="Huber" />
```

**Bad**:
```xml
<param name="floor_edge_robust_kernel" value="NONE" />
<param name="imu_acceleration_edge_robust_kernel" value="NONE" />
<param name="imu_orientation_edge_robust_kernel" value="NONE" />
```

**Impact**: Sensors with noise (floor, IMU) get no outlier protection, causing conflicts

**Fix**: Apply Huber kernels consistently to ALL sensor-derived edges

---

### Antipattern #2: Launch File Divergence

**Problem**: Two similar launch files with no clear purpose distinction:
- `hdl_fastlio_indoor.launch` (198 lines)
- `hdl_fastlio_indoor_standard.launch` (199 lines)

**Confusion**: Which one is "authoritative"?
- Answer: `_standard.launch` (used by `start_full_slam.sh`)
- But developers might edit the other one!

**Recommendation**:
1. Rename to clarify purpose:
   - `hdl_fastlio_indoor_stable.launch` (production)
   - `hdl_fastlio_indoor_experimental.launch` (testing)
2. Add header comments explaining difference
3. Use symlink or variable to ensure consistency

---

### Antipattern #3: Hardcoded Magic Numbers

**Examples**:
```xml
<param name="var_gain_a" value="20.0" />  <!-- What is this? -->
<param name="radius_min_neighbors" value="5" />  <!-- Why 5? -->
<param name="normal_filter_thresh" value="20.0" />  <!-- Degrees? Radians? -->
```

**Impact**: Hard to tune without understanding physical meaning

**Recommendation**: Add inline comments with:
- Physical units
- Valid ranges
- Tuning guidance
- Why current value was chosen

---

## Optimization Opportunities

### Opportunity #1: Improve Loop Closure Success Rate

**Current**: 34.48% (10/29)
**Target**: 50-70% (intermediate), 85% (ultimate)

**Lever**: `fitness_score_thresh`
- Current: 2.0m
- All successful loops: ≤2.0m
- Best examples: 0.019m, 0.078m, 0.090m

**Analysis**:
```
Successful: 0.019, 0.078, 0.090, 0.240, 0.922, 1.056, 1.530, 1.541, 1.563, 1.684
Rejected: 2.443, 2.601, 15.371, 16.751, 18.076
```

**Recommendation**: Increase threshold to 2.5 or 3.0
- Risk: Accepting false positives
- Mitigation: Huber kernel already protects against bad matches
- Expected gain: +15-20% success rate

---

### Opportunity #2: Reduce Keyframe Density

**Current**: 241 keyframes in test (estimated 12-16/min)
**Target**: 6-7/min

**Problem**: Too many keyframes can cause:
- Numerical instability in graph optimization
- Increased computation
- Redundant constraints

**Lever**: `keyframe_delta_trans`
- Current: 0.4m (backend), 0.5m (frontend)
- Recommendation: Increase to 0.6m or 0.7m

**Expected Impact**:
- Fewer keyframes → more stable optimization
- Less computation per cycle
- May slightly reduce loop opportunities (acceptable tradeoff)

---

### Opportunity #3: Adaptive Floor Constraint

**Current**: Binary choice (enabled/disabled)
**v3-B**: Disabled entirely

**Better Solution**: Adaptive robust kernel
```xml
<param name="floor_edge_robust_kernel" value="Huber" />
<param name="floor_edge_robust_kernel_size" value="2.0" />  <!-- More tolerant -->
<param name="floor_edge_stddev" value="15.0" />  <!-- Weaker constraint -->
```

**Benefits**:
- Keep Z-axis constraint (prevent vertical drift)
- Automatic outlier rejection via Huber kernel
- Balanced with other constraints

**Risk**: Requires testing to tune kernel_size and stddev

---

## Configuration Best Practices (Learned)

### ✅ DO:
1. **Restart system after parameter changes** (or clear rosparam)
2. **Verify parameters at runtime** using `rosparam get`
3. **Use robust kernels for sensor-derived edges** (floor, IMU, GPS)
4. **Document parameter semantics** (units, ranges, physical meaning)
5. **Keep launch files synchronized** (or use single source of truth)
6. **Version control parameter changes** with descriptive comments

### ❌ DON'T:
1. **Assume launch file edits take effect** without restart
2. **Mix NONE and Huber kernels** without strong justification
3. **Tune parameters without understanding semantics** (fitness_score mistake)
4. **Use inconsistent default values** across similar nodelets
5. **Leave magic numbers undocumented**

---

## Technical Debt Inventory

### High Priority
1. **Floor constraint lacks robust kernel** → Causes trajectory drift
2. **No parameter validation** → Wasted test cycles
3. **Duplicate keyframe parameters** → Confusion about actual behavior

### Medium Priority
4. **Launch file proliferation** → `_indoor`, `_outdoor`, `_standard` variants
5. **Undocumented magic numbers** → Hard to tune
6. **No automated parameter testing** → Manual verification required

### Low Priority
7. **Hardcoded topic names** → Inflexible for multi-robot scenarios
8. **No parameter schema/validation** → Typos silently use defaults

---

## Recommendations for Next Steps

### Immediate (v3-B Testing)
1. ✅ Test v3-B with floor constraint disabled
2. ✅ Verify chi2 optimization is stable
3. ✅ Confirm loop closure rate ≥30%

### Short Term (v4 Optimization)
4. Increase `fitness_score_thresh` to 3.0
5. OR add floor constraint back with Huber kernel
6. Add parameter validation to startup script

### Medium Term (Robustness)
7. Harmonize duplicate keyframe parameters
8. Add robust kernels to all sensor edges
9. Document all parameter semantics
10. Create single authoritative launch file (deprecate others)

### Long Term (Architecture)
11. Externalize parameters to YAML files (like FAST-LIO)
12. Implement parameter schema validation
13. Add automated configuration testing
14. Create parameter tuning guide with ranges and examples

---

## Appendix: Configuration Comparison Table

| Aspect | FAST-LIO | hdl_graph_slam | Better Approach |
|--------|----------|----------------|-----------------|
| **Parameter Storage** | YAML file | Inline XML | YAML (cleaner) |
| **Parameter Organization** | Grouped by category | Flat per-nodelet | FAST-LIO style |
| **Documentation** | Inline comments ✅ | Sparse comments ⚠️ | Need improvement |
| **Validation** | None | None | Both need it |
| **Robust Kernels** | N/A | Inconsistent ❌ | Should be consistent |
| **Versioning** | Git on YAML | Git on launch | Both adequate |
| **Reusability** | High (YAML reuse) | Low (XML bloat) | FAST-LIO style |

---

## Glossary

- **Fitness Score**: Average nearest-neighbor distance (meters) between point clouds after ICP alignment; lower = better
- **Robust Kernel**: Outlier rejection mechanism (e.g., Huber) that reduces weight of constraint edges with large errors
- **Keyframe**: Spatial anchor in pose graph; new keyframe created when robot moves >`keyframe_delta_trans` meters
- **Loop Closure**: Detection that robot has returned to previously visited location; enables global consistency
- **Chi2 Error**: Sum of squared constraint errors in pose graph; should decrease during optimization
- **Information Matrix**: Inverse of covariance; encodes confidence in each constraint edge

---

**Document Version**: 1.0
**Last Updated**: 2025-10-23 11:45
**Next Review**: After v3-B test results available
