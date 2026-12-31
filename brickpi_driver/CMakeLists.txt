cmake_minimum_required(VERSION 3.16)
project(brickpi_driver LANGUAGES CXX)

if(CMAKE_CXX_COMPILER_ID MATCHES "(GNU|Clang)")
  add_compile_options(-Wall -Wextra)
endif()

find_package(ament_cmake REQUIRED)
find_package(hardware_interface REQUIRED)
find_package(pluginlib REQUIRED)
find_package(rclcpp REQUIRED)
find_package(rclcpp_lifecycle REQUIRED)

# ros2_control hardware plugin for the NXT motors on the original BrickPi (UART)
add_library(brickpi_motors_hardware SHARED src/brickpi_motors.cpp src/brickpi_uart.cpp)
target_compile_features(brickpi_motors_hardware PUBLIC cxx_std_17)
target_include_directories(brickpi_motors_hardware PUBLIC
  $<BUILD_INTERFACE:${PROJECT_SOURCE_DIR}/include>
  $<INSTALL_INTERFACE:include>)
ament_target_dependencies(brickpi_motors_hardware PUBLIC
  hardware_interface pluginlib rclcpp rclcpp_lifecycle)

pluginlib_export_plugin_description_file(hardware_interface brickpi_driver.xml)

install(TARGETS brickpi_motors_hardware LIBRARY DESTINATION lib)
install(DIRECTORY launch config systemd DESTINATION share/${PROJECT_NAME})
install(PROGRAMS scripts/imu_correct.py scripts/sensor_watchdog.py scripts/start_robot.sh scripts/stop_robot.sh
  scripts/motor_recovery.py scripts/robot_agent.py scripts/install_service.sh scripts/env.sh
  DESTINATION lib/${PROJECT_NAME})

if(BUILD_TESTING)
  find_package(ament_cmake_gtest REQUIRED)
  ament_add_gtest(test_brickpi test/test_brickpi.cpp)
  target_link_libraries(test_brickpi brickpi_motors_hardware util)
  find_package(ament_cmake_pytest REQUIRED)
  foreach(name test_sensor_watchdog test_motor_recovery test_robot_agent test_install)
    ament_add_pytest_test(${name} test/${name}.py)
  endforeach()
endif()

ament_package()
