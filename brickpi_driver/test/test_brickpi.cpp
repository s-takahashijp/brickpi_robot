#include <gtest/gtest.h>
#include <pty.h>
#include <unistd.h>

#include <array>
#include <string>
#include <thread>

#include "brickpi_motors/brickpi_uart.hpp"
#include "brickpi_motors/speed_controller.hpp"
#include "brickpi_motors/sync_controller.hpp"

using namespace brickpi_motors;  // NOLINT

TEST(Protocol, RequestsMatchFramesAcceptedByTheBoard)
{
  EXPECT_EQ(make_request(1, {4}), (Bytes{0x01, 0x06, 0x01, 0x04}));
  EXPECT_EQ(
    make_request(2, {5, 250, 0, 0, 0}), (Bytes{0x02, 0x06, 0x05, 0x05, 0xfa, 0, 0, 0}));
  EXPECT_EQ(make_values_payload({}), (Bytes{3, 0, 0, 0}));
}

TEST(Protocol, PacksSpeedDirectionEnable)
{
  const auto p = make_values_payload({MotorOutput{100, true}, MotorOutput{-300, true}});
  const uint32_t bits = p[1] | (p[2] << 8) | (p[3] << 16);
  EXPECT_EQ(bits & 3u, 0u);
  EXPECT_EQ((bits >> 2) & 0x3ffu, (100u << 2) | 1u);
  EXPECT_EQ((bits >> 12) & 0x3ffu, (255u << 2) | 3u);
}

TEST(Protocol, DecodesRepliesCapturedFromTheBoard)
{
  Bytes data;
  std::array<int32_t, 2> counts{};
  Bytes reply{0x1b, 0x07, 0x03, 0x0e, 0x3c, 0xba, 0xff, 0xff, 0x0f};
  ASSERT_TRUE(parse_reply(reply, data));
  ASSERT_TRUE(parse_encoders(data, counts));
  EXPECT_EQ(counts[0], -5959);
  EXPECT_EQ(counts[1], 0);
  reply[4] ^= 1;
  EXPECT_FALSE(parse_reply(reply, data));
  EXPECT_FALSE(parse_encoders({3, 0xff, 0xff}, counts));  // truncated
}

TEST(Uart, TalksToAFakeBoardAndTimesOut)
{
  int master = -1, slave = -1;
  char name[128];
  ASSERT_EQ(openpty(&master, &slave, name, nullptr, nullptr), 0);
  BrickPiUart uart;
  std::string error;
  ASSERT_TRUE(uart.open(name, error)) << error;
  EXPECT_FALSE(uart.emergency_stop(1));  // silent board
  uint8_t junk[64];
  ASSERT_GT(::read(master, junk, sizeof(junk)), 0);
  std::thread board([&] {
      uint8_t buffer[64];
      const uint8_t reply[] = {0x05, 0x01, 0x04};
      if (::read(master, buffer, sizeof(buffer)) > 0) {
        EXPECT_EQ(::write(master, reply, 1), 1);  // split reply
        EXPECT_EQ(::write(master, reply + 1, 2), 2);
      }
    });
  EXPECT_TRUE(uart.emergency_stop(1));
  board.join();
  ::close(slave);
  ::close(master);
}

TEST(Speed, TracksASimulatedMotorBothWays)
{
  for (double target : {4.0, -8.0}) {
    SpeedController c;
    double v = 0.0;
    int pwm = 0;
    for (int i = 0; i < 100; ++i) {
      v += (pwm / 22.0 - v) * 0.05 / 0.1;
      pwm = c.update(target, v, 0.05);
      EXPECT_LE(std::abs(pwm), 255);
    }
    EXPECT_NEAR(v, target, 0.2);
    EXPECT_FALSE(c.stalled());
    EXPECT_EQ(c.update(0.0, v, 0.05), 0);
  }
}

TEST(Speed, CutsOutputWhenTheMotorDoesNotFollow)
{
  for (double measured : {0.0, -3.0}) {
    SpeedController c;
    int pwm = 0;
    for (int i = 0; i < 200; ++i) {pwm = c.update(3.0, measured, 0.05);}
    EXPECT_TRUE(c.stalled());
    EXPECT_EQ(pwm, 0);
    c.update(0.0, 0.0, 0.05);
    EXPECT_FALSE(c.stalled());
    EXPECT_GT(c.update(3.0, 0.0, 0.05), 0);
  }
}

TEST(Speed, IgnoresInvalidCommands)
{
  SpeedController c;
  EXPECT_EQ(c.update(std::nan(""), 0.0, 0.05), 0);
}

namespace
{
struct Drive
{
  double lead = 0.0;       // wheel 0 ahead of wheel 1, relative to the commands [rad]
  double mid_lead = 0.0;   // the same after 3 s
  double ripple = 0.0;     // largest speed error in the last 3 s [rad/s]
  double min_speed = 0.0;  // most negative speed along the command [rad/s]
};

// Two motors with different friction and gain, 0.5 deg encoders, one cycle of delay, 20 Hz.
Drive simulate(double ksync, std::array<double, 2> command, double friction0, double friction1)
{
  SpeedGains gains;
  gains.ki = 60.0;
  std::array<SpeedController, 2> speed{SpeedController(gains), SpeedController(gains)};
  SyncController sync(ksync);
  const std::array<double, 2> friction{friction0, friction1}, motor_gain{0.075, 0.068};
  std::array<double, 2> v{}, x{}, seen{}, seen_v{}, travel{};
  std::array<int, 2> pwm{};
  Drive result;
  const double dt = 0.05;
  for (int k = 0; k < 200; ++k) {
    for (int i = 0; i < 2; ++i) {
      for (int s = 0; s < 10; ++s) {
        const double drive = std::max(0.0, std::abs(pwm[i]) - friction[i]) * motor_gain[i];
        v[i] += ((pwm[i] < 0 ? -drive : drive) - v[i]) * (dt / 10) / 0.1;
        x[i] += v[i] * dt / 10;
      }
      const double q = std::floor(x[i] / (M_PI / 360)) * (M_PI / 360);
      seen_v[i] = (q - seen[i]) / dt;
      seen[i] = q;
      if (command[i] != 0.0) {
        result.min_speed = std::min(result.min_speed, v[i] * (command[i] > 0 ? 1 : -1));
      }
      if (k >= 140) {result.ripple = std::max(result.ripple, std::abs(v[i] - command[i]));}
    }
    // Travel commanded up to this moment, before the command of the coming cycle is added.
    result.lead = (x[0] - travel[0]) - (x[1] - travel[1]);
    if (k == 60) {result.mid_lead = result.lead;}
    const auto target = sync.update(command, seen, dt);
    for (int i = 0; i < 2; ++i) {
      pwm[i] = speed[i].update(target[i], seen_v[i], dt);
      travel[i] += command[i] * dt;
      EXPECT_FALSE(speed[i].stalled());
    }
  }
  return result;
}
}  // namespace

TEST(Sync, RemovesTheLagOfTheSlowerWheelEitherWay)
{
  for (double sign : {1.0, -1.0}) {
    for (bool swap : {false, true}) {
      const double c = 3.571 * sign;
      const auto off = simulate(0.0, {c, c}, swap ? 15 : 45, swap ? 45 : 15);
      const auto on = simulate(1.5, {c, c}, swap ? 15 : 45, swap ? 45 : 15);
      printf("cmd %+.2f swap %d: lead off %.3f, on 3s %.3f / 10s %.3f, ripple %.3f\n",
        c, swap, off.lead, on.mid_lead, on.lead, on.ripple);
      EXPECT_GT(std::abs(off.lead), 0.2);
      EXPECT_LT(std::abs(on.lead), 0.05);
      EXPECT_LT(std::abs(on.mid_lead), 0.15);
      EXPECT_LT(on.ripple, 0.3);
      EXPECT_GE(on.min_speed, -1e-9);
    }
  }
}

TEST(Sync, KeepsTheCommandedRatioWhenTurning)
{
  for (std::array<double, 2> c : {std::array<double, 2>{2.0, 4.0}, {-2.5, 2.5}}) {
    const auto on = simulate(1.5, c, 40, 20);
    printf("turn %.1f %.1f: lead %.3f ripple %.3f\n", c[0], c[1], on.lead, on.ripple);
    EXPECT_LT(std::abs(on.lead), 0.08);
    EXPECT_LT(on.ripple, 0.3);
  }
}

TEST(Sync, IsBoundedAndCanBeDisabled)
{
  SyncController sync(1.5);
  sync.update({2.0, 2.0}, {0.0, 0.0}, 0.05);
  const auto t = sync.update({2.0, 2.0}, {100.0, 0.0}, 0.05);  // absurd lead
  EXPECT_NEAR(t[0], 1.4, 1e-9);
  EXPECT_NEAR(t[1], 2.6, 1e-9);
  const auto one = sync.update({2.0, 0.0}, {100.0, 0.0}, 0.05);
  EXPECT_EQ(one[1], 0.0);  // a wheel commanded to stand still stays off
  sync.update({0.0, 0.0}, {100.0, 0.0}, 0.05);  // stop forgets the old difference
  EXPECT_NEAR(sync.update({2.0, 2.0}, {100.0, 0.0}, 0.05)[0], 2.0, 1e-9);
  SyncController off(0.0);
  off.update({2.0, 2.0}, {0.0, 0.0}, 0.05);
  EXPECT_EQ(off.update({2.0, 2.0}, {100.0, 0.0}, 0.05)[0], 2.0);
}
