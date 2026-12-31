cmake_minimum_required(VERSION 3.8)
project(brickpi_robot_description)

find_package(ament_cmake REQUIRED)

install(DIRECTORY urdf launch rviz config meshes scripts
  DESTINATION share/${PROJECT_NAME}
  PATTERN "*Zone.Identifier" EXCLUDE)   # left by Windows on downloaded files

ament_package()
