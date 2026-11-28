# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.021 |
| アプリ名 | しまの郵便屋さん：道順パズル / Island Post: Route Puzzle |
| サポート URL | https://github.com/enludus-daily/app-20261128-island-post/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261128-island-post/blob/main/PRIVACY.md |
| 年齢区分の答え | すべて「なし」の想定（暴力・ギャンブル・Web 閲覧・生成 AI・ユーザー生成コンテンツなし）→ 4+。入力は本人 |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ。ビルドの答えは asc が NO で入れる） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：懐中電灯・効果音・占いなどではないゲーム。道順の決まり（時間・速達・小包・道具・倒木）と、解き手で決める日の入り、住人 24 人・おみやげ 72 個・小島 8 つの中身がある。
- 既存のアプリとの意味のある違い：iOS で「島の住人へ配達する道順パズル × 仲良し度で橋がかかって島が広がる」は見当たらない（README の比べた表）。
- 長く使える価値（4.2）：日付で決まる毎日の島・続けた日数・仲良し度とおみやげ図鑑・少しずつ開く小島。
- 他社の名前・商標・見た目を使っていないか：使っていない。島ぐらしゲームから借りたのは「住人と仲良くなって島が育つ」という仕組みだけで、名前・住人・絵はすべてオリジナル（絵は自作の Canvas）。キーワードにも他社の名前を入れていない。
- Apple Intelligence：使わない。

## 収益の道筋（本人が選ぶ）

- 買い切り（StoreKit 2）の Pro ¥480（`com.enludus.daily.021.pro`）。理由と勝算の表は README の「課金」。
- 枠 021 の App が App Store Connect にまだ無いため、商品は未作成（App が足されたら asc.yml の products で作る）。

## App プライバシーの答え（下書き。申告は本人。公開 API がない）

- データの収集：**なし**（根拠：通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ）。足りない画面は本人と相談。

## 本人がすること

- [ ] App プライバシーを申告する（API がない）
- [ ] 年齢区分を答える
- [ ] TestFlight で動作を確かめる（内部テストのグループ `daily-internal` に自動で配信される）
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
