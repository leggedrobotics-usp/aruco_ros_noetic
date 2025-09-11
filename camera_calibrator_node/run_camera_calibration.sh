#!/bin/bash

# Script to build and run the calibration container with a stable GUI setup.

# Define a fixed name for our container for easy management.
CONTAINER_NAME="ros_calibration_container"

# Define a function to handle cleanup when the script is interrupted.
#cleanup() {
#    echo ""
#    echo "--- Cleaning up resources ---"
#    
#    echo "Stopping and removing container: $CONTAINER_NAME"
#    # The '|| true' prevents errors if the container doesn't exist.
#    docker stop $CONTAINER_NAME > /dev/null 2>&1 || true
#    docker rm $CONTAINER_NAME > /dev/null 2>&1 || true
#
#    # Clean up X11 forwarding rules.
#    xhost -local:root 2>/dev/null
#
#    echo "Cleanup complete."
#    # Exit the script cleanly.
#    exit 0
#}

# Set the trap to call the cleanup function on exit signals.
trap cleanup INT TERM EXIT

# --- Main Script Execution ---
echo "=== Starting ROS Camera Calibration Setup ==="

# 1. Enable X11 forwarding for GUI applications from the container.
echo "Enabling X11 forwarding..."
xhost +local:root

# 2. Build the Docker image, forcing a rebuild only if needed.
#    Remove --no-cache for faster builds after the first success.
echo "Building Docker image..."
docker build -t ros_camera_calibration .

# 3. Ensure any old container with the same name is removed.
echo "Removing old container (if it exists)..."
docker stop $CONTAINER_NAME > /dev/null 2>&1 || true
docker rm $CONTAINER_NAME > /dev/null 2>&1 || true

# 4. Start the persistent container in the background.
# 4. Start the persistent container in the background.
echo "Starting persistent container in the background..."
docker run -d \
    --name $CONTAINER_NAME \
    --privileged \
    -e DISPLAY=$DISPLAY \
    -v /tmp/.X11-unix:/tmp/.X11-unix \
    -v "$(pwd)/../calib:/ros_ws/calib_output" \
    ros_camera_calibration \
    tail -f /dev/null # This command keeps the container alive.

echo "Waiting for container to initialize..."
sleep 5

# 5. Define the commands to be executed in the new terminals.
ROS_LAUNCH_CMD="docker exec -it $CONTAINER_NAME bash -c 'source /ros_ws/devel/setup.bash && roslaunch Aruco_ros_noetic realsense_calibration.launch'"
RQT_IMAGE_CMD="docker exec -it $CONTAINER_NAME bash -c 'source /ros_ws/devel/setup.bash && rqt_image_view'"
RQT_SERVICE_CMD="docker exec -it $CONTAINER_NAME bash -c 'source /ros_ws/devel/setup.bash && rqt --standalone rqt_service_caller'"

# 6. Open the control terminals.
echo "Opening control terminals..."

# The '; exec bash' is crucial to keep the tab open if the primary command exits.
gnome-terminal --tab --title="ROS Launch" -- bash -c "$ROS_LAUNCH_CMD; exec bash"
sleep 2
gnome-terminal --tab --title="RQT Image View" -- bash -c "$RQT_IMAGE_CMD; exec bash"
sleep 2
gnome-terminal --tab --title="RQT Service Caller" -- bash -c "$RQT_SERVICE_CMD; exec bash"

# --- Final Step: Keep the main script alive ---
echo -e "\n=== Setup Complete ===\n"
echo "All control windows have been launched."
echo "You can now use the RQT windows to perform the calibration."
echo "Press Ctrl+C in THIS terminal to stop the container and clean up."
echo ""

# This loop keeps the script alive until Ctrl+C is pressed,
# preventing the 'trap cleanup EXIT' from triggering prematurely.
while true; do
    sleep 1
done
