#pragma once
// UART protocol of the original BrickPi / BrickPi+ (two ATmega328, 500 kbaud).
//   request: [address, checksum, length, data...]  checksum = address + length + sum(data)
//   reply:   [checksum, length, data...]           checksum = length + sum(data)
// Chip address 1 drives PORT_A / PORT_B, address 2 drives PORT_C / PORT_D.

#include <array>
#include <cstdint>
#include <string>
#include <vector>

namespace brickpi_motors
{
struct MotorOutput
{
  int pwm = 0;          // -255 .. 255
  bool enable = false;  // false: float
};

using Bytes = std::vector<uint8_t>;

Bytes make_request(uint8_t address, const Bytes & data);
Bytes make_values_payload(const std::array<MotorOutput, 2> & motors);
// Returns true when a complete reply with a valid checksum was parsed.
bool parse_reply(const Bytes & reply, Bytes & data);
// Encoder counts (2 per degree of motor rotation) of the two motors of one chip.
bool parse_encoders(const Bytes & data, std::array<int32_t, 2> & counts);

class BrickPiUart
{
public:
  ~BrickPiUart();
  bool open(const std::string & device, std::string & error);
  void close();
  bool is_open() const {return fd_ >= 0;}

  bool set_timeout(uint8_t address, uint32_t milliseconds);
  bool emergency_stop(uint8_t address);
  bool exchange_values(
    uint8_t address, const std::array<MotorOutput, 2> & motors, std::array<int32_t, 2> & counts);

private:
  bool transfer(uint8_t address, const Bytes & payload, Bytes & data);
  bool transfer_once(const Bytes & request, Bytes & data);
  int fd_ = -1;
};
}  // namespace brickpi_motors
