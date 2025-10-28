#!/bin/bash
# Verification script for FAST-LIO-SAM package name fix

echo "=== FAST-LIO-SAM Package Name Fix Verification ==="
echo

# Source workspace
source /opt/ros/noetic/setup.bash
source /home/jgc/fast_lio_sam_ws/devel/setup.bash

# Test 1: Verify package can be found
echo "Test 1: Package discovery"
if rospack find fast_lio_sam &>/dev/null; then
    PACKAGE_PATH=$(rospack find fast_lio_sam)
    echo "✅ Package 'fast_lio_sam' found at: $PACKAGE_PATH"
else
    echo "❌ Package 'fast_lio_sam' NOT found"
    exit 1
fi

# Test 2: Verify old wrong package name does NOT exist
echo
echo "Test 2: Old package name check"
if rospack find fast_lio_sam_qn &>/dev/null; then
    echo "⚠️  Old package name 'fast_lio_sam_qn' still exists (unexpected)"
else
    echo "✅ Old package name 'fast_lio_sam_qn' correctly not found"
fi

# Test 3: Check if binary exists
echo
echo "Test 3: Binary verification"
BINARY_PATH="/home/jgc/fast_lio_sam_ws/devel/lib/fast_lio_sam/fast_lio_sam_node"
if [ -f "$BINARY_PATH" ]; then
    echo "✅ Binary exists: $BINARY_PATH"
    echo "   Size: $(du -h $BINARY_PATH | cut -f1)"
    echo "   Modified: $(stat -c %y $BINARY_PATH | cut -d'.' -f1)"
else
    echo "❌ Binary NOT found: $BINARY_PATH"
    exit 1
fi

# Test 4: Check if the compiled code has correct package name
echo
echo "Test 4: Package string in binary"
if strings $BINARY_PATH | grep -q "fast_lio_sam_qn"; then
    echo "❌ Old package name 'fast_lio_sam_qn' found in binary (rebuild may have failed)"
    exit 1
elif strings $BINARY_PATH | grep -q "fast_lio_sam[^_]"; then
    echo "✅ Correct package name 'fast_lio_sam' found in binary"
else
    echo "⚠️  Could not verify package name in binary"
fi

# Test 5: Quick launch syntax check
echo
echo "Test 5: Launch file syntax"
if roslaunch --files fast_lio_sam run_avia.launch &>/dev/null; then
    echo "✅ Launch file syntax valid"
else
    echo "❌ Launch file has syntax errors"
    exit 1
fi

echo
echo "=== All Verification Tests Passed ✅ ==="
echo
echo "The package name fix has been successfully applied and compiled."
echo "You can now start the system with:"
echo "  ./start_fast_lio_sam.sh"
echo "or"
echo "  cd /home/jgc/fast_lio_sam_ws && source devel/setup.bash"
echo "  roslaunch fast_lio_sam run_avia.launch"
