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

## 更新のしかた

変更は PC で行い、GitHub を通して Raspberry Pi に届けます。メインブランチは `release` です。

### 1. PC で変更して push する

```bash
cd <ワークスペース>/src/brickpi_robot
git add -A && git commit -m "変更の内容"
git push
```

操作画面（`brickpi_navigation2/app`）を変えたときは、コミットの前に `app/tool/build_web.sh` で `web/` を作り直します（Flutter が必要です）。

### 2. PC に反映する

`brickpi_navigation2` を変えたときだけ必要です。別の PC では、先に `git pull` します。

```bash
cd <ワークスペース> && source install/setup.bash
ros2 run brickpi_navigation2 stop_navigation.sh
colcon build --symlink-install --packages-select brickpi_navigation2
ros2 run brickpi_navigation2 start_navigation.sh
```

最後にブラウザを再読み込みします。

### 3. Raspberry Pi に反映する

`brickpi_driver` か `brickpi_robot_description` を変えたときに必要です。ロボットを使っていないときに、最後まで続けて実行してください。`--symlink-install` でビルドしているので、`git pull` した時点で、動作中のスクリプトや設定ファイルも置き換わります。

```bash
cd <ワークスペース>/src/brickpi_robot && git pull
cd <ワークスペース>
colcon build --symlink-install --packages-select brickpi_driver brickpi_robot_description
sudo systemctl restart brickpi-agent.service brickpi-robot.service
```

`brickpi_driver/systemd/` の中身が変わったときは、最後の行の代わりに `source install/setup.bash && ros2 run brickpi_driver install_service.sh` を実行します。
`/etc/brickpi/robot.conf` は更新しても変わりません。`brickpi_driver/config/robot.conf` に項目が増えたときは、手で書き足します。

動いているかは、画面の「ロボットとの接続」か、Pi の `journalctl -u brickpi-robot.service -f` で確かめます。

### 前の版に戻す

```bash
git log --oneline          # 戻したい変更を探す
git revert <コミット>       # その変更を打ち消すコミットを作る
git push
```

そのあと、上の 2 と 3 で反映します。

## セキュリティ

操作画面、gRPC、ロボットの再起動の受け口に認証はありません。信頼できるネットワークで使ってください。

## ライセンス

MIT（[LICENSE](LICENSE)）。ただし、ロボットの 3D データの一部とフォントは第三者のものです。
[brickpi_robot_description/THIRD_PARTY.md](brickpi_robot_description/THIRD_PARTY.md) と [brickpi_navigation2/app/README.md](brickpi_navigation2/app/README.md) を見てください。
