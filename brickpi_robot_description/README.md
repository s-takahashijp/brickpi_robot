# brickpi_robot_description

> **ロボット側の起動は `brickpi_driver` パッケージに移しました（2026-12-29）。**
> モーター・LiDAR・IMU・オドメトリの起動ファイルと設定は `brickpi_driver` にあります。
> このパッケージはロボットのモデル（URDF・メッシュ）だけを持ちます。
> 新しい Pi への入れ方は `brickpi_driver/README.md`、3D データの出所は `THIRD_PARTY.md` にあります。
> 起動: `ros2 run brickpi_driver start_robot.sh`（以下の `bringup.launch.py` の説明は古い内容を含みます。
> `bringup.launch.py` 自体は `brickpi_driver` の `driver.launch.py` を呼ぶだけになりました）


ROS 2 用の URDF/xacro パッケージ。LEGO NXT 差動二輪台車（`BrickPi_Navigation.io`）に
Hokuyo UST-20LX ×2 と BrickPi3/Raspberry Pi ベースを載せた構成です。

```
urdf/
  brickpi_robot.urdf.xacro   トップレベル（搭載位置はここで調整）
  lego_base.xacro            LEGO 台車（駆動輪 2 + 後部キャスター）
  hokuyo_ust20lx.xacro       UST-20LX マクロ（gz-sim の lidar センサ定義つき）
  brickpi_base.xacro         2 階建てアクリルタワー（1F: 単三×8 電池ボックス、2F: RPi + BrickPi3 + Ether ハブ）
  cables.xacro               配線（見た目のみ）。meshes/cables.obj を scripts/make_cables.py で生成
  common.xacro               マテリアルと慣性マクロ
launch/display.launch.py     1 台で確認用：robot_state_publisher + joint_state_publisher_gui + RViz
launch/robot.launch.py       ロボット側（RPi）：robot_state_publisher だけ（モーターなし）
launch/bringup.launch.py     ロボット側（RPi）：ros2_control（BrickPi3 モーター）+ robot_state_publisher + メッシュ配信
config/brickpi3_controllers.yaml  diff_drive_controller / joint_state_broadcaster の設定
urdf/brickpi3_ros2_control.xacro  BrickPi3 の ros2_control ハードウェア定義
launch/rviz.launch.py        ノート PC 側：RViz だけ（URDF は /robot_description トピックから受け取る）
config/cyclonedds.xml        Wi-Fi でマルチキャスト発見が効かないとき用の CycloneDDS 設定
rviz/robot.rviz
config/diff_drive.yaml       wheel_radius / wheel_separation など
meshes/                      Studio モデルから変換した OBJ+MTL（base / left_wheel / right_wheel / caster）、
                             Hokuyo 公式 STEP から変換した ust_20lx.obj、六角支柱の単位メッシュ
scripts/ldraw2mesh.py        .io → リンク別 OBJ 変換スクリプト（Studio 同梱の LDraw ライブラリを使用）
```

## 見た目（visual）について

`use_meshes:=true`（既定）で LEGO 部分は `BrickPi_Navigation.io` の実形状（低ポリ版、約 15 万三角形）を表示します。
`use_meshes:=false` にすると箱・円柱の近似形状になります。衝突形状（collision）は常に箱・円柱です。

Studio でモデルを変更したら、次のコマンドでメッシュを作り直せます（Windows 上の Python 3 + numpy）：

```bash
set LDRAW_LOWRES=1
python scripts/ldraw2mesh.py BrickPi_Navigation.io "C:\Program Files\Studio 2.0\ldraw" meshes
```

リンクの振り分けは `scripts/ldraw2mesh.py` の `group_of()` で決めています
（駆動軸上のタイヤ・リム・ハブ・アクスル → 車輪、`nxt_caster` サブモデル → キャスター、残り → base）。

## 使い方

```bash
cd ~/ros2_ws/src && cp -r /path/to/brickpi_robot_description .
cd ~/ros2_ws && rosdep install --from-paths src -i -y && colcon build --packages-select brickpi_robot_description
source install/setup.bash
ros2 launch brickpi_robot_description display.launch.py
# gz-sim 用タグも出す場合
xacro $(ros2 pkg prefix brickpi_robot_description)/share/brickpi_robot_description/urdf/brickpi_robot.urdf.xacro gazebo:=true
```

## モーターの接続（旧型 BrickPi / BrickPi+）

現在の URDF は旧型 BrickPi（UART、`/dev/ttyAMA0`）用の `brickpi_motors` プラグインを使います。
Pi 側は `/boot/firmware/config.txt` に `enable_uart=1` と `dtoverlay=disable-bt` が必要です。
次の節は BrickPi3 基板を使う場合の旧手順で、その場合は `urdf/brickpi3_ros2_control.xacro` のプラグイン指定を戻します。

## BrickPi3 モーター（jfrancis71/ros2_brickpi3）との接続

`ros2_brickpi3` の `brickpi3_motors` は ros2_control のハードウェアプラグインです。配布版は**ジョイント名そのもの**を
BrickPi3 のポート名（`PORT_A`〜`PORT_D`）として解釈しますが、このパッケージではジョイント名を
`left_wheel_joint` / `right_wheel_joint` のままにし、ポートは ros2_control のジョイントパラメータ `lego_port`
（既定：左 `PORT_C`、右 `PORT_B`、launch 引数 `left_port` / `right_port`）で指定します。
そのためプラグインに小さなパッチが必要です（`lego_port` パラメータがあればそれを使い、無ければ従来どおりジョイント名を使う）：

```bash
cd ~/ros2_ws/src/ros2_brickpi3          # ros2_brickpi3 を clone した場所
git apply ~/colcon_ws/src/brickpi_robot_description/scripts/brickpi3_motors_lego_port_param.patch
cd ~/ros2_ws && colcon build --packages-select brickpi3_motors && source install/setup.bash
```

```bash
# ros2_brickpi3 のワークスペースをビルド・source 済みで
sudo apt install ros-$ROS_DISTRO-controller-manager ros-$ROS_DISTRO-diff-drive-controller ros-$ROS_DISTRO-joint-state-broadcaster
ros2 launch brickpi_robot_description bringup.launch.py serve_meshes:=true
ros2 topic pub -r 10 /cmd_vel geometry_msgs/msg/Twist "{linear: {x: 0.1}}"   # 動作確認
```

`bringup.launch.py` が起動するもの：`ros2_control_node`（BrickPi3 プラグイン）、`joint_state_broadcaster`（→ `/joint_states`、
RViz で車輪が回る）、`diff_drive_controller`（`/cmd_vel` → モーター、`/odom` と `odom→base_footprint` TF）、`robot_state_publisher`。
エンコーダは 1 度刻みで、プラグインが rad / rad/s に換算します（`gear_ratio` 1.0 = 直結）。
Humble / Iron では `/cmd_vel` は `geometry_msgs/Twist`、Jazzy 以降は `TwistStamped`（yaml の `use_stamped_vel` 行を外す）。

## 実機構成：RPi でモーターノード、ノート PC で RViz

1. パッケージはラズパイ側だけで OK です。ノート PC 側は `rviz2` があれば十分（下記 `serve_meshes:=true` を使う場合）。
   メッシュを `package://` で参照する既定の設定では、ノート PC 側にもパッケージが必要になります。
2. 両方で同じ `ROS_DOMAIN_ID` を設定し、`ROS_LOCALHOST_ONLY` は未設定か 0 にする。
3. RPi 側（SSH 先）：
   ```bash
   ros2 launch brickpi_robot_description robot.launch.py serve_meshes:=true   # /robot_description, TF, メッシュ配信
   ros2 run <brickpi_pkg> <motor_node>                                        # モーターノード
   ```
   `serve_meshes:=true` にすると URDF 内のメッシュ参照が `http://<ラズパイIP>:8000/xxx.obj` になり、
   `meshes/` を配信する HTTP サーバー（`python3 -m http.server`）が一緒に起動します。RViz は
   resource_retriever（libcurl）で .obj と .mtl を取りに来るので、手元にパッケージを置く必要がありません。
   ラズパイに複数のアドレスがある場合は `robot_ip:=192.168.x.x` で明示してください（ポートは `mesh_port`）。
   ```bash
   ```
   `bringup.launch.py` を使えば joint_state_broadcaster が `/joint_states`（`left_wheel_joint`, `right_wheel_joint`、rad）を出すので RViz の車輪が回ります。
   出さない場合は `robot.launch.py fake_joints:=true` で静止姿勢になります。
4. ノート PC 側（パッケージ無しの場合）：
   ```bash
   ros2 topic list            # /robot_description と /tf が見えることを確認
   rviz2
   ```
   RViz で Add → RobotModel、Description Source を **Topic**、Description Topic を `/robot_description` に設定。
   Fixed Frame は `base_footprint`（odom があるなら `odom`）。パッケージを入れてあるなら
   `ros2 launch brickpi_robot_description rviz.launch.py` で設定済みの画面が開きます。
   `curl http://<ラズパイIP>:8000/base.mtl` が通ればメッシュ配信は届いています。

**繋がらないとき**：Wi-Fi ではマルチキャストが通らないことが多いので、両方で
`RMW_IMPLEMENTATION=rmw_cyclonedds_cpp` と `CYCLONEDDS_URI=file://.../config/cyclonedds.xml`
（Peer に両機の IP を記入）を設定するか、`ros2 run fastdds discovery` の Discovery Server を使ってください。
ファイアウォール（ufw）で UDP 7400 番台を開けることも確認を。

## 座標系と主要寸法

- REP-103 / REP-105 準拠。`base_footprint`（地面、駆動軸の真下）→ `base_link`
- +x = 駆動輪側（前）、キャスターは −x（後ろ）
- 1 LDU = 0.4 mm で Studio の座標から換算

| 項目 | 値 |
|---|---|
| タイヤ半径 / 幅 | 0.028 m / 0.026 m（Tire 56×26 balloon） |
| 輪距（中心間） | 0.1496 m |
| キャスター旋回軸 | x = −0.120 m（`nxt_caster` サブモデル）、車輪中心 z ≈ 0.009 m |
| デッキ上面 | z = 0.072 m |
| 前 LiDAR | x = +0.020 m、走査面 z ≈ 0.122 m、yaw 0 |
| 後 LiDAR | x = −0.140 m、走査面 z ≈ 0.122 m、yaw π（前後 LiDAR の中心間 160 mm） |
| IMU（RT-USB-9AXIS-00） | z = 0.235 m（実測）、部品の面が上。加速度 Z は静止時に約 −1 g と逆に出るので、傾きの計算には使わない。x・y・yaw は仮の値で、`brickpi_robot.urdf.xacro` の `imu_x` / `imu_y` / `imu_yaw` で直す。`bringup.launch.py use_imu:=true` で起動 |
| 電子機器タワー | 110×100 mm のアクリル板 3 枚（t2）+ 50 mm 六角支柱（対辺 5 mm）×4 ×2 段、デッキ中央。1F 電池ボックス（単三 4 本 ×2 段、58×62×32）、2F RPi+BrickPi3（85×56×32）と ELECOM ハブ（55×38×16） |
| 総質量（電池込み） | 約 1.22 kg（概算値） |

## フレーム一覧

`base_footprint`, `base_link`, `left_wheel_link`, `right_wheel_link`,
`caster_swivel_link`, `caster_wheel_link`, `tower_link`, `battery_link`, `brickpi_link`, `ethub_link`,
`front_laser_base_link`, `front_laser_link`（scan 原点）,
`rear_laser_base_link`, `rear_laser_link`（scan 原点）

urg_node2 の `frame_id` には `front_laser_link` / `rear_laser_link` を指定してください。

## 配線

`scripts/make_cables.py` の `WAYPOINTS` に経由点（base_link 座標・m）を書いてチューブ化しています。
既定の経路は推定なので、実機に合わせて経由点を直してから `python3 scripts/make_cables.py` で再生成してください。

| ケーブル | 色 | 既定の経路 |
|---|---|---|
| nxt_left / nxt_right | 黒 | モーター前面の RJ12 ポート → タワー側面を上がって 2F の BrickPi3（+y 側の辺） |
| eth_front_lidar / eth_rear_lidar | 青 | UST のケーブル突起 → −y 側を上がって 2F のハブ |
| eth_hub_rpi | 青 | ハブ → RPi の +x 辺の Ethernet ジャック |
| power_battery_brickpi | 赤 | 1F 電池ボックス → 2F BrickPi3 |

LiDAR の電源線（12 V）は給電元が分からないので入れていません。

## 調整が必要そうな箇所

- **UST-20LX の走査面高さ** `scan_height`（既定 0.0495 m）は STEP モデルの光学窓（底面から 35〜64 mm）の中央です。外形図の値と数 mm 違う可能性があります。
- UST-20LX のケーブル部は筐体の後ろ（−x）に 35 mm 突き出ます。前後 LiDAR のケーブル部がタワー 1F の空間（電池ボックス）と干渉する配置になっているので、実機の配置に合わせて調整してください。
- **LiDAR の搭載位置・向き**は `brickpi_robot.urdf.xacro` の `front_lidar_x` / `rear_lidar_x` / `lidar_y` と `rpy` で変更できます。
- **質量・慣性**は箱・円柱近似の概算です。Gazebo で使う場合は実測値に差し替えてください。
- **タワーの寸法**（板のサイズ、支柱位置、各機器の寸法と配置）は `brickpi_robot.urdf.xacro` の `brickpi_tower` 呼び出しの引数で変更できます。既定値は推定です。
- LiDAR の走査面（z ≈ 119 mm）は 1F の支柱（74〜124 mm）の高さを通るため、各 LiDAR の後方視野に支柱が写ります。`laser_filters` 等で角度マスクをかけるか、LiDAR を高い位置に載せ替えてください。
- キャスターのメッシュは `nxt_caster` サブモデル全体を `caster_swivel_link` に載せています（車輪は回りません。`caster_wheel_link` は衝突用の球のみ）。
- Studio のキャスター車輪は駆動輪の接地面より約 3 mm 低い位置にあります（`mesh_info.json` の bbox 参照）。Gazebo で使う場合は Studio 側で高さを合わせるか、`caster_wheel_z` を調整してください。
