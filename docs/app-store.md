# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.029 |
| アプリ名 | わたりかぜ：風で渡り鳥を南へ / Flockwind: Migration Puzzle |
| サポート URL | https://github.com/enludus-daily/app-20261206-wind-flock/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261206-wind-flock/blob/main/PRIVACY.md |
| 年齢区分の答え | すべて「なし」の想定（暴力なし。鷹が鳥を「さらう」のは影の絵が飛び去るだけで、血や傷の表現はない。ギャンブル・Web 閲覧・生成 AI・ユーザー間の交流なし）。本人が入力 |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ。ビルドの答えは asc が NO で入れる） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：懐中電灯・効果音・壁紙・単純なタイマー・占いなどではなく、決まりと 168 の空を持つパズルゲーム
- 既存のアプリとの意味のある違い：置ける風に限りがある・鷹は仲間から離れた小さな群れを狙う・はぐれた鳥を次の空で拾える、の渡り鳥パズル（Skyward Journey は解のないアート系、Spirits は 2010 年から更新なし）
- 長く使える価値（4.2）：毎日の旅（日付で鳥と 7 つの空）・決まった旅 4 本・続けた日・鳥の図鑑 12 種。168 の空はすべて解ける
- 他社の名前・商標・見た目を使っていないか：名前・説明・キーワードに他社のアプリ名・商標を入れていない（「直接動かさず導く」型の仕組みだけ借り、絵・名前はオリジナル。鳥の名前は和名と英名の一般名）
- 前の日までのアプリとの違い：12/2 こえだの巣（鳥の巣を積む）とは鳥がかぶるが、遊び（風を置いて群れを導く）・視点（遠い空を横から）・色（空の青 → 金）が違う
- Apple Intelligence：使わない

## 収益の道筋（本人が選ぶ）

- 買い切りの Pro ¥480（StoreKit 2、com.enludus.daily.029.pro）。中身・比べたアプリ・勝算の表は README の「課金」
- 理由：空が毎月増え続けるわけではないので、サブスクにしない。広告は入れない（データの収集なしを保つ）

## App プライバシーの答え（下書き。申告は本人。公開 API がない）

- データの収集：**なし**（根拠：通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ）。日本語：home_ja・play_ja・flight_ja・hawk_ja・result_ja・journey_ja。英語：home@en・play@en・flight@en・hawk@en・result@en・journey@en。審査用の課金の画像 `docs/iap/paywall.png` は、TestFlight（サンドボックスで商品が読める）で撮る（CI では商品が読めず「いまは購入できません」の画面になるため）

## 本人がすること

- [ ] 枠 029 の App を App Store Connect に足す（足したら daily-ideas の slots.json を free → 次のセッションが TestFlight・products・metadata を出す）
- [ ] App プライバシーを申告する（API がない）
- [ ] 年齢区分を答える
- [ ] TestFlight で動作を確かめる（内部テストのグループ `daily-internal` に自動で配信される）
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
