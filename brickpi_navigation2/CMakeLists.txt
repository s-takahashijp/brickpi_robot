cmake_minimum_required(VERSION 3.16)
project(brickpi_navigation2)

find_package(ament_cmake REQUIRED)
find_package(ament_cmake_python REQUIRED)

# ---- gRPC API: Python code generated from proto/ into the Python package brickpi_nav_api
find_program(PROTOC protoc REQUIRED)
find_program(GRPC_PYTHON_PLUGIN grpc_python_plugin REQUIRED)
set(GEN ${CMAKE_CURRENT_BINARY_DIR}/gen)
set(PROTO ${CMAKE_CURRENT_SOURCE_DIR}/proto/brickpi_nav_api/nav.proto)
add_custom_command(
  OUTPUT ${GEN}/brickpi_nav_api/nav_pb2.py ${GEN}/brickpi_nav_api/nav_pb2_grpc.py ${GEN}/brickpi_nav_api/__init__.py
  COMMAND ${CMAKE_COMMAND} -E make_directory ${GEN}/brickpi_nav_api
  COMMAND ${PROTOC} -I ${CMAKE_CURRENT_SOURCE_DIR}/proto --python_out=${GEN} --grpc_out=${GEN}
          --plugin=protoc-gen-grpc=${GRPC_PYTHON_PLUGIN} ${PROTO}
  COMMAND ${CMAKE_COMMAND} -E touch ${GEN}/brickpi_nav_api/__init__.py
  DEPENDS ${PROTO}
  COMMENT "Generating the Python gRPC code")
add_custom_target(brickpi_nav_api ALL DEPENDS ${GEN}/brickpi_nav_api/nav_pb2.py)
ament_python_install_package(${PROJECT_NAME})
ament_get_python_install_dir(PYTHON_INSTALL_DIR)
install(DIRECTORY ${GEN}/brickpi_nav_api DESTINATION ${PYTHON_INSTALL_DIR})

install(DIRECTORY launch config proto web DESTINATION share/${PROJECT_NAME})
install(PROGRAMS scripts/nav_server scripts/start_navigation.sh scripts/stop_navigation.sh
  DESTINATION lib/${PROJECT_NAME})

if(BUILD_TESTING)
  find_package(ament_cmake_pytest REQUIRED)
  ament_add_pytest_test(unit test
    ENV PYTHONPATH=${GEN}:${CMAKE_CURRENT_SOURCE_DIR}:$ENV{PYTHONPATH})
endif()

ament_package()
