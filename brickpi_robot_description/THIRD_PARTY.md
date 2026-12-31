# 第三者の素材

このパッケージの LICENSE（MIT）は、自作の URDF・スクリプト・設定に適用されます。次のメッシュは第三者のデータから変換したもので、元のデータの条件に従います。

| ファイル | 元のデータ | 配布前に確認すること |
|---|---|---|
| `meshes/base.obj` `left_wheel.obj` `right_wheel.obj` `caster.obj` | BrickLink Studio のモデルを、Studio 同梱の LDraw 部品ライブラリで形状にしたもの（`scripts/ldraw2mesh.py`） | LDraw の部品は著作者表示が必要なライセンスです。Studio 独自の部品が含まれる場合は、その条件も確認が必要です |
| `meshes/ust_20lx.obj` | 北陽電機が配布する `UST-10_20LX.STEP` | 変換した形状を再配布してよいか、北陽電機の利用条件 |

LEGO 部分の形状は LDraw Parts Library（<https://www.ldraw.org/>）の部品を使っています。LEGO はレゴグループの商標で、同社はこのパッケージに関与していません。

`meshes/cables.obj` と `meshes/hex_standoff_unit.obj` は自作です。

これらのメッシュを外して使う場合は、上の 5 つの `.obj` と対応する `.mtl` を除き、`use_meshes:=false` で使います（箱と円柱の形で表示されます。走行や地図作成には影響しません）。
