# brickpi_driver

ロボットの Raspberry Pi で動かすもの一式です。Pi にはセンサーとモーターのドライバーだけを置き、
地図作り・自己位置推定・経路計画は PC 側（`brickpi_navigation2`）で動かします。

| 内容 | 場所 |
|---|---|
| NXT モーター（旧 BrickPi、UART）の ros2_control プラグイン `brickpi_driver/BrickPiMotorsHardware` | `src/` `include/` `test/` |
| LiDAR（UST-20LX ×2）の起動と、自分の車体・配線を消すフィルター | `launch/lidar.launch.py` `config/lidar_filters.yaml` |
| IMU（RT-USB-9AXIS-00）の起動、ゼロ点と加速度の符号の補正 | `launch/imu.launch.py` `scripts/imu_correct.py` |
| 車輪 + IMU のオドメトリ（robot_localization） | `launch/ekf.launch.py` `config/ekf.yaml` |
| センサーのドライバーをつなぎ続ける見張り役 | `scripts/sensor_watchdog.py` |
| 全体の起動 | `launch/driver.launch.py` `scripts/start_robot.sh` `scripts/stop_robot.sh` |
| 電源を入れるだけで起動する仕組み、モーター基板の自動復帰、PC からの再起動の受け口 | `systemd/` `scripts/install_service.sh` `scripts/motor_recovery.py` `scripts/robot_agent.py` |
| ロボットごとに変える値（ポート、アドレス） | `config/robot.conf` |

ロボットのモデル（URDF・メッシュ）は `brickpi_robot_description` を使います。

## 新しい Raspberry Pi に入れる

前提は Raspberry Pi 4、Ubuntu 24.04、ROS 2 Jazzy です。

1. `/boot/firmware/config.txt` に `enable_uart=1` と `dtoverlay=disable-bt` を書き、`sudo usermod -aG dialout $USER` を実行して、Pi を再起動します。
2. Pi の有線 LAN を LiDAR と同じネットワークにします（LiDAR が 192.168.1.10 と .11 なら、例えば 192.168.1.100/24）。
3. ワークスペースの `src` にこのリポジトリ（`brickpi_robot`）を置き、残りを取り込んでビルドします。ワークスペースの場所と名前は自由です。

   ```bash
   cd <ワークスペース>
   vcs import --recursive src < src/brickpi_robot/brickpi_driver/dependencies.repos
   rosdep update && rosdep install -i -y --from-paths src/brickpi_robot/brickpi_driver src/brickpi_robot/brickpi_robot_description src/urg_node2
   colcon build --packages-up-to brickpi_driver
   source install/setup.bash
   ```

4. 自動起動を入れます。実行したユーザーで動くように設定されます。

   ```bash
   ros2 run brickpi_driver install_service.sh
   ```

5. `/etc/brickpi/robot.conf` のポートとアドレスを確かめ、変えたら `sudo systemctl restart brickpi-agent.service brickpi-robot.service` を実行します。

更新するときは、ビルドし直してから `sudo systemctl restart brickpi-agent.service brickpi-robot.service` を実行します。ワークスペースを移したときや `systemd/` の内容が変わったときは、もう一度 `install_service.sh` を実行します（`robot.conf` は残ります）。
取り除くときは `install_service.sh --uninstall` です。

## 自分のロボットに合わせる

| 変えるもの | 場所 |
|---|---|
| モーターのポート、LiDAR のアドレス、IMU のデバイス、画面用のポート | `/etc/brickpi/robot.conf`（ひな形は `config/robot.conf`） |
| 車輪の半径と間隔、速度と加速度の上限 | `config/controllers.yaml` |
| LiDAR から消す方向（車体や配線が写る角度） | `config/lidar_filters.yaml` |
| LiDAR と IMU の取り付け位置、見た目 | `brickpi_robot_description` の `urdf/brickpi_robot.urdf.xacro` |

下の 3 つには、作者のロボットで測った値が入っています。同じ形に組んだ場合も、`lidar_filters.yaml` は配線しだいで変わるので測り直してください。

`ros2 launch brickpi_driver driver.launch.py` を直接使うと `robot.conf` は読まれません。起動引数で指定するか、`start_robot.sh` を使います。

## 起動と停止

Pi の電源を入れると、ドライバー一式が自動で起動します（systemd の `brickpi-robot.service`）。手で操作するときは次のとおりです。

```bash
sudo systemctl restart brickpi-robot.service    # 起動し直す（start / stop も同じ。パスワードは不要）
ros2 run brickpi_driver stop_robot.sh           # 止める（サービスで動いていればサービスを止めます）
journalctl -u brickpi-robot.service -f          # ログを見る
ros2 run brickpi_driver start_robot.sh          # サービスを止めたうえで、端末で直接動かすとき。Ctrl+C で停止
```

PC の画面（brickpi_navigation2）の「ロボットとの接続」からも起動・再起動できます。そのための受け口
`robot_agent.py` が、ドライバーとは別に常に動いています（`brickpi-agent.service`、ポート 7450）。
認証はないので、同じネットワークにいる人は誰でもロボットのプログラムを起動し直せます。信頼できるネットワークで使ってください。
答えるのは `GET /status`（プログラムが動いているか、モーター基板・LiDAR・IMU が見えているか）と
`POST /restart`（`brickpi-robot.service` の起動し直し、約 20 秒）の 2 つだけです。
`POST /restart?parts=motors,lidar,imu` のように部分を指定すると、ほかを動かしたまま、その部分だけを起動し直します（約 10 秒）。
モーターは `motor_recovery.py` に SIGUSR1 を送り、LiDAR と IMU はドライバーを終了させます（launch が起動し直します）。
プログラム全体が動いていないときや、IMU が USB から消えているときは、全体を起動し直します。

サービスは起動のたびに次のことをします。

- IMU が USB に現れていなければ、USB ポートの電源を入れ直します（`/usr/local/sbin/brickpi-usb-reset`。この IMU は Pi の電源投入時に認識に失敗するため）。
- モーター基板（BrickPi）の応答が 6 秒止まったら、モーターのプログラムを止めて基板を 1 秒ごとに呼び、応答が安定して戻ったらモーターのプログラムとコントローラーだけを起動し直します（`motor_recovery.py` が終了コード 75 で終わり、`driver.launch.py` がその組を起動し直します）。LiDAR、IMU、位置の推定（EKF）は動いたままです。EKF は車輪からは速度だけを使うので、車輪のオドメトリ（`/odom`）が 0 に戻っても、ロボットの位置（`/odometry/filtered`）は続きます。電池をあとからつないだときや、途中で外れたときも、戻れば自動でつながります。

起動してから約 5 秒間はロボットを動かさないでください（IMU のゼロ点を測ります）。
通信は Zenoh です（PC が Docker / WSL の中にあり、DDS が届かないため）。Pi の別の端末から
ロボットのトピックを見るときは `export RMW_IMPLEMENTATION=rmw_zenoh_cpp` が必要です。

## センサーの自動復帰

LiDAR と IMU は、Pi より後に電源を入れても、途中で電源やケーブルが外れても、戻れば自動でつながり直します。
`sensor_watchdog.py` が各センサーのデータを 1 秒ごとに確かめ、次のように動きます。

- センサーが応答しないあいだは、5 秒おきに接続をやり直します。
- 動いていたドライバーのデータが 6 秒止まったら、そのドライバーを終了させます。launch が自動で起動し直し、最初からつなぎ直します。

ログ（`journalctl -u brickpi-robot.service`）には、状態が変わったときだけ次の行が出ます。

| ログ | 意味 |
|---|---|
| `the sensor does not answer (power? cable?); trying again every 5 s` | センサーが見つからない。電源とケーブルを確認 |
| `active but no data; restarting the driver` | データが止まったのでつなぎ直している |
| `data is arriving` | 正常に戻った |

モーター基板（BrickPi）は `motor_recovery.py` が見ています（「起動と停止」を参照）。ログには `the motor board (BrickPi) does not answer` と、戻ったときの `the motor board answers: starting the motor programs again` が出ます。

## トピック

| トピック | 内容 |
|---|---|
| `/cmd_vel`（購読、TwistStamped） | 速度指令。0.5 秒届かないと止まります |
| `/scan_front` `/scan_rear` | LiDAR（40 Hz、車体と配線の方向を除去済み）。`*_raw` は除去前 |
| `/imu/data` | 補正済みの IMU（100 Hz）。`/imu/data_raw` は補正前 |
| `/odometry/filtered`、TF `odom → base_footprint` | 車輪の速度 + IMU の旋回 |
| `/odom` | 車輪だけのオドメトリ |
| `/joint_states` `/robot_description` `/tf_static` | ロボットのモデル |

磁気センサー（`/imu/mag`）は使っていません（モバイルバッテリーと磁石の影響が大きいため）。

## ビルドとテスト

```bash
cd <ワークスペース>
colcon build --symlink-install --packages-select brickpi_driver brickpi_robot_description
colcon test --packages-select brickpi_driver && colcon test-result --verbose
```

## ハードウェアの前提

- 旧 BrickPi または BrickPi+（UART `/dev/ttyAMA0`。BrickPi3 では動きません）。`/boot/firmware/config.txt` に `enable_uart=1` と `dtoverlay=disable-bt`
- 左車輪 PORT_C、右車輪 PORT_B
- LiDAR: 前 192.168.1.10、後ろ 192.168.1.11（`robot.conf` で変えられます）
- IMU: USB、部品の面が上、地上 23.5 cm
- 配線を動かしたら `config/lidar_filters.yaml` の角度を測り直してください

## ライセンス

MIT（`LICENSE`）。`urg_node2` は北陽電機のパッケージで、含めずに `dependencies.repos` から取り込みます。
ロボットの 3D データには第三者の素材があります。配布する前に `brickpi_robot_description/THIRD_PARTY.md` を見てください。
