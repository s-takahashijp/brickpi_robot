#include "brickpi_motors/brickpi_uart.hpp"

#include <fcntl.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <termios.h>
#include <unistd.h>

#include <algorithm>
#include <cerrno>
#include <chrono>
#include <cstdlib>
#include <cstring>

namespace brickpi_motors
{
namespace
{
constexpr uint8_t MSG_VALUES = 3;
constexpr uint8_t MSG_E_STOP = 4;
constexpr uint8_t MSG_TIMEOUT = 5;
constexpr int REPLY_TIMEOUT_MS = 8;
constexpr int ATTEMPTS = 2;

void add_bits(Bytes & bytes, std::size_t & offset, int count, uint32_t value)
{
  for (int i = 0; i < count; ++i, ++offset) {
    if (offset / 8 >= bytes.size()) {bytes.push_back(0);}
    if ((value >> i) & 1u) {bytes[offset / 8] |= static_cast<uint8_t>(1u << (offset % 8));}
  }
}

bool get_bits(const Bytes & bytes, std::size_t & offset, int count, uint32_t & value)
{
  if (offset + count > bytes.size() * 8) {return false;}
  value = 0;
  for (int i = 0; i < count; ++i, ++offset) {
    value |= static_cast<uint32_t>((bytes[offset / 8] >> (offset % 8)) & 1u) << i;
  }
  return true;
}
}  // namespace

Bytes make_request(uint8_t address, const Bytes & data)
{
  const auto length = static_cast<uint8_t>(data.size());
  uint8_t checksum = static_cast<uint8_t>(address + length);
  for (uint8_t b : data) {checksum = static_cast<uint8_t>(checksum + b);}
  Bytes request{address, checksum, length};
  request.insert(request.end(), data.begin(), data.end());
  return request;
}

Bytes make_values_payload(const std::array<MotorOutput, 2> & motors)
{
  Bytes bits;
  std::size_t offset = 0;
  add_bits(bits, offset, 1, 0);  // no encoder offset for either motor
  add_bits(bits, offset, 1, 0);
  for (const auto & motor : motors) {
    const uint32_t speed = static_cast<uint32_t>(std::min(std::abs(motor.pwm), 255));
    add_bits(
      bits, offset, 10,
      (speed << 2) | (motor.pwm < 0 ? 2u : 0u) | (motor.enable ? 1u : 0u));
  }
  bits.insert(bits.begin(), MSG_VALUES);
  return bits;
}

bool parse_reply(const Bytes & reply, Bytes & data)
{
  if (reply.size() < 3 || reply[1] == 0 || reply.size() != reply[1] + 2u) {return false;}
  uint8_t checksum = 0;
  for (std::size_t i = 1; i < reply.size(); ++i) {
    checksum = static_cast<uint8_t>(checksum + reply[i]);
  }
  if (checksum != reply[0]) {return false;}
  data.assign(reply.begin() + 2, reply.end());
  return true;
}

bool parse_encoders(const Bytes & data, std::array<int32_t, 2> & counts)
{
  if (data.empty() || data[0] != MSG_VALUES) {return false;}
  const Bytes bits(data.begin() + 1, data.end());
  std::size_t offset = 0;
  std::array<uint32_t, 2> widths{};
  for (auto & width : widths) {
    if (!get_bits(bits, offset, 5, width)) {return false;}
  }
  std::array<int32_t, 2> result{};
  for (std::size_t i = 0; i < 2; ++i) {
    uint32_t raw = 0;
    if (!get_bits(bits, offset, static_cast<int>(widths[i]), raw)) {return false;}
    const auto magnitude = static_cast<int32_t>(raw >> 1);
    result[i] = (raw & 1u) ? -magnitude : magnitude;
  }
  counts = result;
  return true;
}

BrickPiUart::~BrickPiUart() {close();}

bool BrickPiUart::open(const std::string & device, std::string & error)
{
  close();
  fd_ = ::open(device.c_str(), O_RDWR | O_NOCTTY | O_NONBLOCK | O_CLOEXEC);
  if (fd_ < 0) {
    error = "cannot open " + device + ": " + std::strerror(errno);
    return false;
  }
  termios tio{};
  if (ioctl(fd_, TIOCEXCL) != 0 || tcgetattr(fd_, &tio) != 0) {
    error = device + ": " + std::strerror(errno);
    close();
    return false;
  }
  cfmakeraw(&tio);
  tio.c_cflag |= CLOCAL | CREAD;
  tio.c_cflag &= ~(CSTOPB | CRTSCTS);
  if (cfsetspeed(&tio, B500000) != 0 || tcsetattr(fd_, TCSANOW, &tio) != 0) {
    error = device + ": cannot set 500000 baud: " + std::strerror(errno);
    close();
    return false;
  }
  tcflush(fd_, TCIOFLUSH);
  return true;
}

void BrickPiUart::close()
{
  if (fd_ >= 0) {
    ::close(fd_);
    fd_ = -1;
  }
}

bool BrickPiUart::transfer_once(const Bytes & request, Bytes & data)
{
  tcflush(fd_, TCIFLUSH);
  if (::write(fd_, request.data(), request.size()) != static_cast<ssize_t>(request.size())) {
    return false;
  }
  const auto deadline =
    std::chrono::steady_clock::now() + std::chrono::milliseconds(REPLY_TIMEOUT_MS);
  Bytes reply;
  while (reply.size() < 2 || reply.size() < reply[1] + 2u) {
    const auto left = std::chrono::duration_cast<std::chrono::milliseconds>(
      deadline - std::chrono::steady_clock::now()).count();
    pollfd p{fd_, POLLIN, 0};
    if (left <= 0 || ::poll(&p, 1, static_cast<int>(left)) <= 0) {return false;}
    uint8_t buffer[64];
    const ssize_t n = ::read(fd_, buffer, sizeof(buffer));
    if (n <= 0) {return false;}
    reply.insert(reply.end(), buffer, buffer + n);
  }
  return parse_reply(reply, data) && data[0] == request[3];
}

bool BrickPiUart::transfer(uint8_t address, const Bytes & payload, Bytes & data)
{
  if (fd_ < 0) {return false;}
  const Bytes request = make_request(address, payload);
  for (int i = 0; i < ATTEMPTS; ++i) {
    if (transfer_once(request, data)) {return true;}
  }
  return false;
}

bool BrickPiUart::set_timeout(uint8_t address, uint32_t ms)
{
  Bytes data;
  return transfer(
    address, {MSG_TIMEOUT, static_cast<uint8_t>(ms), static_cast<uint8_t>(ms >> 8),
      static_cast<uint8_t>(ms >> 16), static_cast<uint8_t>(ms >> 24)}, data);
}

bool BrickPiUart::emergency_stop(uint8_t address)
{
  Bytes data;
  return transfer(address, {MSG_E_STOP}, data);
}

bool BrickPiUart::exchange_values(
  uint8_t address, const std::array<MotorOutput, 2> & motors, std::array<int32_t, 2> & counts)
{
  Bytes data;
  return transfer(address, make_values_payload(motors), data) && parse_encoders(data, counts);
}
}  // namespace brickpi_motors
