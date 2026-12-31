# brickpi_robot

LEGO の差動二輪ロボット（Raspberry Pi 4 + 旧 BrickPi、Hokuyo UST-20LX ×2、RT-USB-9AXIS-00）を、
ブラウザの画面から操作し、地図を作り、自動で走らせるための ROS 2 Jazzy のパッケージ一式です。

| パッケージ | 入れる場所 | 内容 |
|---|---|---|
| [brickpi_driver](brickpi_driver/README.md) | Raspberry Pi | モーター、LiDAR、IMU、オドメトリ、自動起動 |
| [brickpi_robot_description](brickpi_robot_description/README.md) | Raspberry Pi | ロボットのモデル（URDF、メッシュ） |
| [brickpi_navigation2](brickpi_navigation2/README.md) | PC | 地図作成（Cartographer）、自動走行（Nav2）、操作画面とサーバー |

```
ブラウザ ── HTTP / gRPC-Web ── PC（brickpi_navigation2）── Zenoh ── Raspberry Pi（brickpi_driver）── モーター・センサー
```

## 入れ方

Raspberry Pi でも PC でも、ワークスペースの `src` にこのリポジトリを置き、**それぞれに必要なパッケージだけ**をビルドします。

```bash
cd <ワークスペース>/src
git clone <このリポジトリの URL> brickpi_robot
```

- Raspberry Pi: [brickpi_driver/README.md](brickpi_driver/README.md) の「新しい Raspberry Pi に入れる」
- PC: [brickpi_navigation2/README.md](brickpi_navigation2/README.md) の「新しい PC に入れる」

ワークスペース全体を `colcon build` する場合は、使わないパッケージのフォルダーに空のファイル `COLCON_IGNORE` を置くと対象から外れます。

操作画面、gRPC、ロボットの再起動の受け口に認証はありません。信頼できるネットワークで使ってください。

## ライセンス

MIT（[LICENSE](LICENSE)）。ただし、ロボットの 3D データの一部とフォントは第三者のものです。
[brickpi_robot_description/THIRD_PARTY.md](brickpi_robot_description/THIRD_PARTY.md) と [brickpi_navigation2/app/README.md](brickpi_navigation2/app/README.md) を見てください。
