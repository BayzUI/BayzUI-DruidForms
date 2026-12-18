<!--
CurseForge Project ID: 1785738
CurseForge title: BayzUI Druid Forms - One-Key Smart Shapeshift Macro
CurseForge slug: bayzui-druid-forms
CurseForge categories: Class: Druid, Action Bars
CurseForge summary (EN): Smart one-button druid shapeshift automatically choosing aquatic, travel, cat, bear or indoor form with zero taint.
CurseForge summary (KO): 단축키 하나로 물속·야외·실내·전투 상황에 맞는 드루이드 변신을 자동 선택하는 전투 안전 원버튼 변신 애드온.
-->
# BayzUI - Druid Forms

**English** · [한국어](#한국어)

One key for the right druid form in WoW Forever: Aquatic Form in water, Travel Form outdoors, Cat Form indoors and the form of your choice in combat. Only the forms you have learned are used, so it follows your level. An on-screen button shows what the next press does.

![Settings window](https://raw.githubusercontent.com/BayzUI/BayzUI-DruidForms/main/docs/images/ui_en.png)

*In-game screenshots with the addon set to English. The game client is Korean, so game text such as zone, item and spell names stays Korean. Character and player names and chat text are blurred.*

## Features

### One key
- **Swimming** (also in combat): Aquatic Form, if enabled. Already aquatic: it stays.
- **Out of combat, outdoors**: Travel Form (Cat Form if not learned yet), or your mount if you pick it (a favorite from your mount collection first, only mounts you can ride); while moving or where mounts aren't allowed, Travel Form instead.
- **Out of combat, indoors**: Cat Form (can be turned off to stay as you are).
- **Press again outdoors or indoors**: back to caster form.
- **In combat**: Bear, Cat, Caster or Moonkin, your choice (Bear by default). Pressing again never drops the form; from another form it changes in one press.
- **Modifiers** (any time, can be turned off): Shift = Bear, Ctrl = Cat, Alt = leave form. Shift and Ctrl keep you in the form if you are already in it.
- **Form wheel** (can be turned off): hold the key and a wheel of your forms opens at the mouse. Move toward a form and let go to take it, also in combat; a tap does the usual press, and letting go in the middle after a hold cancels.
- The choice is made by the game's macro conditions, so it works in combat. The settings show the current macro; a macro too long for one button (long spell names) is split up and run in parts automatically.

### Key binding
- Click the key button in the settings and press a key: keyboard keys, mouse wheel, middle and side mouse buttons. Esc cancels.
- Or bind it in the game's Key Bindings under "AddOns".
- Chat tells you when the key's old action is replaced, and when Shift/Ctrl + that key is already bound to something else (Bear/Cat then won't work with it).
- Follows the game's "cast on key down" setting; with the form wheel on, a tap acts when you let go of the key.

### On-screen button
- Left-click to shift. The icon shows the form the next press gives.
- The key in the top right corner, the combat form in the bottom left.
- Hover for a tooltip with the key, the combat form and the rules.
- Ctrl + drag to move. Show or hide, size 24–64 and reset position in the settings.

### Quick menu
- Right-click the on-screen button: pick the combat form, toggle the water / outdoors / indoors rules and the modifiers, set the key or open the settings.
- Forms you have not learned are grey, with the level (or talent) that teaches them. Changes made in combat apply as soon as it ends.

## Gamepad
- With the gamepad UI on, BayzUI windows work with a gamepad: D-pad to move, A (✕) to press, X (□) for right-click, LB/RB to scroll, B (○) to close. A key guide in your pad's button style shows under the window.
- With no game window open, press **View (Back) / Create** to move to the BayzUI frames on screen. Press it again or B to go back.
- To use another button: Key Bindings > AddOns > BayzUI > "Gamepad: move to / leave the BayzUI frames" (with BayzUI-MapFinder installed).

## Record sharing
- Shared by all BayzUI addons and **on by default**: quest NPCs, rare monster sightings, item drops and gathering spots you have seen yourself are shared with other BayzUI users.
- `/bzshare on` / `off`, `/bzshare channel on` / `off`, `/bzshare status`

## Commands
- `/bzdf` or `/드루이드` — open the settings

Druids only; nothing happens on other classes.

Languages: English, 한국어, Deutsch, Français, Español, Русский, 简体中文, 繁體中文.

---

## 한국어

WoW Forever용 드루이드 변신 애드온입니다. 단축키 하나로 물속에서는 수중 생물 변신, 야외에서는 날쌘 동물 변신, 실내에서는 표범 변신, 전투 중에는 고른 변신을 합니다. 배운 변신만 쓰므로 레벨에 따라 자동으로 맞춰지고, 화면 버튼이 지금 누르면 될 변신을 보여 줍니다.

![설정창](https://raw.githubusercontent.com/BayzUI/BayzUI-DruidForms/main/docs/images/ui_ko.png)

*실제 게임 화면입니다(WoW Forever, 한국어 클라이언트). 캐릭터 · 다른 플레이어 이름과 채팅 내용은 가렸습니다.*

## 기능

### 단축키 하나로
- **물속** (전투 중에도): 수중 생물 변신(켰을 때). 이미 수중 생물이면 그대로.
- **전투 밖 · 야외**: 날쌘 동물 변신(아직 없으면 표범). 탈것을 고르면 탈것을 타고(탈것 도감의 즐겨찾기 먼저, 탈 수 있는 것만), 움직이는 중이거나 탈것을 못 타는 곳이면 날쌘 동물로 바뀝니다.
- **전투 밖 · 실내**: 표범 변신(끄면 실내에서는 그대로).
- **야외·실내에서 다시 누르면**: 원래 모습.
- **전투 중**: 곰 · 표범 · 원래 모습 · 달빛야수 중 고른 변신(기본 곰). 다시 눌러도 풀리지 않고, 다른 변신 중이어도 한 번에 바뀝니다.
- **보조키** (언제나, 끌 수 있음): Shift = 곰, Ctrl = 표범, Alt = 변신 풀기. Shift·Ctrl은 이미 그 변신이면 그대로 유지합니다.
- **변신 원판** (끌 수 있음): 단축키를 길게 누르면 마우스 자리에 변신 원판이 나옵니다. 고를 변신 쪽으로 마우스를 옮겨 떼면 그 변신을 하고(전투 중에도), 짧게 누르면 기본 동작, 길게 눌렀다가 가운데에서 떼면 취소합니다.
- 판단은 게임 매크로 조건으로 하므로 전투 중에도 동작합니다. 설정 창에서 지금 쓰는 매크로를 볼 수 있고, 주문 이름이 길어 매크로가 한 번에 들어가지 않으면 자동으로 나눠 실행합니다.

### 단축키 지정
- 설정 창에서 단축키 버튼을 누르고 쓸 키를 누릅니다. 키보드, 마우스 휠, 가운데·옆 버튼 모두 가능하고 Esc는 취소입니다.
- 게임 단축키 설정의 "애드온" 항목에서도 지정할 수 있습니다.
- 그 키의 기존 동작이 바뀌거나, Shift/Ctrl + 그 키가 이미 다른 기능에 쓰이고 있으면 대화창에 알려 줍니다(그 조합으로는 곰/표범 변신이 동작하지 않습니다).
- 게임 설정의 "키를 누를 때 시전" 여부를 그대로 따릅니다. 단, 변신 원판을 켜 두면 짧게 누를 때도 키를 뗄 때 동작합니다.

### 화면 버튼
- 왼쪽 클릭으로 변신합니다. 아이콘은 지금 누르면 될 변신으로 바뀝니다.
- 오른쪽 위에 단축키, 왼쪽 아래에 전투 중 변신을 표시합니다.
- 마우스를 올리면 단축키·전투 중 변신·규칙을 툴팁으로 보여 줍니다.
- Ctrl + 드래그로 이동. 설정 창에서 표시 여부, 크기(24~64), 위치 초기화.

### 빠른 설정
- 화면 버튼을 오른쪽 클릭하면 전투 중 변신, 물속·야외·실내 규칙, 보조키를 바로 바꾸고 단축키 지정이나 설정 창 열기로 갈 수 있습니다.
- 배우지 않은 변신은 회색이고, 옆에 배우는 레벨(또는 특성)이 나옵니다. 전투 중에 바꾸면 전투가 끝나는 대로 적용됩니다.

## 게임패드
- 게임패드 UI를 켜면 BayzUI 창을 패드로 다룰 수 있습니다. 방향키로 이동, A(✕)로 누르기, X(□)로 오른쪽 클릭, LB/RB로 스크롤, B(○)로 닫기입니다. 창 아래에 연결된 패드 모양으로 키 안내가 나옵니다.
- 블리자드 창이 열려 있지 않을 때 **보기(Back) / Create 버튼**을 누르면 화면의 BayzUI 프레임으로 이동합니다. 다시 누르거나 B를 누르면 돌아갑니다.
- 다른 버튼을 쓰려면: 설정 > 단축키 > 애드온 > BayzUI > "게임패드: BayzUI 창으로 이동/돌아가기" (BayzUI-MapFinder 설치 시)

## 기록 공유
- 모든 BayzUI 애드온이 함께 쓰며 **기본으로 켜져 있습니다**. 직접 확인한 퀘스트 NPC, 희귀 몬스터 목격, 아이템 드롭, 채집 위치를 다른 BayzUI 사용자와 나눕니다.
- `/bzshare on` / `off` (또는 `/공유`), `/bzshare channel on` / `off`, `/bzshare status`

## 명령어
- `/bzdf` 또는 `/드루이드` — 설정창 열기

드루이드 전용입니다. 다른 직업에서는 아무것도 하지 않습니다.

지원 언어: English, 한국어, Deutsch, Français, Español, Русский, 简体中文, 繁體中文.

---

**Support:** If you find this addon useful, you can support its development. [Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

**후원:** 애드온이 도움이 되셨다면 개발 후원으로 응원해 주세요. [Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

---

## Part of the BayzUI Suite (19 Modular Addons)

All **BayzUI** addons share a unified look, combat-safe architecture, gamepad navigation, and optional cross-addon integrations:

| Addon | Focus | Slash |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) | Categorized bags & empty bag groups, alt bank viewer, AH price history, gold ledger & quick junk bar for WoW Forever. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | Find BiS & instant gear upgrades for DPS/Tank/Heal with drop sources, crafting, quests, wishlist & 3-color bag arrows. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | Compact party & raid grid for one-click class buffs and instant poison/disease/curse/magic dispels, combat-safe. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | Shared offline database for the BayzUI suite: items, Forever drops, raids, dungeons, quests, recipes & NPC spots. | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) **(this addon)** | Smart one-button druid shapeshift automatically choosing aquatic, travel, cat, bear or indoor form with zero taint. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D dungeon & raid routes with live in-dungeon position tracking, shortest-path nav, loot & LFG search. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lightweight Lua error, taint & blocked-action catcher with clean stack traces and one-click copy for WoW Forever. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | One-key fishing with automatic lure & rod swap, catch journal, session stats and guild-shared fish pool map markers. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) | Clean dedicated flight master map displaying taxi points, travel times and flight costs without world map icon clutter. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | Customize fonts and scaling independently for game UI, chat frames, floating combat numbers and nameplates (CJK ready). | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | Drag, Ctrl+Wheel resize and permanently save positions for default WoW UI frames with combat-safe layout restoration. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) | Auto-sorted LFG dungeon chat board, easy recruitment poster, watch/ignore player notes & 100% silent addon layer swap. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | Offline world map database for NPCs, mobs, quests, hunter pets, herb/ore heatmaps, road routing & 3D waypoint arrow. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | Browse learned & unlearned profession recipes in one tabbed window, track alt crafters and inspect reagent usage tooltips. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | All-in-one Forever quest tracker, map pins, auto accept/turn-in, Tier 0.5/1 & Undermine tracker, PvP Hub & XP summary. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | Modern unified tooltips with live auction prices, 7-day trends, gear score, unit inspect, guild info & alt bag counts. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) | Real-time 9-language chat translator (EN/KO/ZH/JA/RU/DE/FR/ES) with WoW terms, gamer slang dictionary & spam filter. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | Sleek player, target, focus, pet, party & raid unit frames with threat glow, castbars, heal prediction & raid readiness. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | Auto-grouped utility action bar for potions, food, hearthstone, class buffs, professions & cooldowns with clean styling. | `/bzub, /bzbar` |

## BayzUI 통합 애드온 시리즈 (19종)

모든 **BayzUI** 애드온은 통일된 디자인·전투 안전 구조·게임패드 조작 및 상호 연동을 지원합니다:

| 애드온 | 주요 기능 | 명령어 |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) | 분류별 통합 가방·가방 종류별 빈 칸 분류, 부캐 가방·은행, 경매장 시세 그래프·장바구니, 골드 원장, 잡템 빠른 삭제. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | 직업·레벨별 BiS 및 즉시 업그레이드 장비 탐색, 던전·제작·퀘스트 출처 안내, 위시리스트, 가방 3색 업그레이드 화살표. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | 파티·공격대 직업 버프와 독·질병·저주·마법 디버프 해제를 클릭 한 번으로 시전하는 전투 안전 보조 그리드. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | BayzUI 애드온들이 함께 쓰는 오프라인 게임 자료 (아이템, Forever 드롭, 던전·레이드, 제조법, 퀘스트, NPC 위치). | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) **(현재 애드온)** | 단축키 하나로 물속·야외·실내·전투 상황에 맞는 드루이드 변신을 자동 선택하는 전투 안전 원버튼 변신 애드온. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D 던전·레이드 공략 경로, 던전 내 실시간 위치 추정·최단 경로 내비게이션, 드롭 필터, LFG 바로가기. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lua 오류·애드온 차단·경고를 깔끔한 창에 모아 원클릭으로 복사할 수 있는 경량 오류 수집기. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | 원버튼 낚시, 자동 미끼·낚싯대 착용, 세션 통계, 어종 도감, 세계지도 낚시 포인트·물고기 떼 공유. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) | 비행 조련사 대화 시 다른 애드온 아이콘 없이 목적지·요금·예상 비행 시간만 깔끔하게 보여주는 전용 비행 지도. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | 게임 UI·채팅창·전투 숫자·이름표의 글꼴과 크기를 각각 자유롭게 바꾸는 다국어(한글/CJK 완벽 대응) 글꼴 변경기. | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | 기본 게임 UI 창을 드래그로 자유롭게 이동·저장하고 Ctrl+마우스 휠로 크기를 조절하는 전투 안전 창 이동기. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) | 채팅 파티 모집 글 던전별 자동 정리, 모집 글 작성기, 관심·차단 플레이어 메모, 채팅 도배 없는 100% 무음 위상 이동. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | 오프라인 월드맵 몬스터·NPC·퀘스트·사냥꾼 야수 검색, 서식지 히트맵, 도로 경로 안내, 시체 웨이포인트 화살표. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | 전문 기술 창 옆에 배우지 않은 전문 기술 탭을 추가해 전체 제조법·획득처·재료 용도·부캐 보유 기술을 한눈에 확인. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | 퀘스트 추적기·지도 핀·자동 수락/완료(호위 보호), Forever Tier 0.5/1·언더마인 일일·PvP 허브·레벨업 성장 요약. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | 캐릭터·NPC·아이템·주문·퀘스트 통합 스타일 툴팁, 경매장 시세·7일 추세, 장비 점수·살펴보기, 부캐 보유 수량. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) | 9개 언어(한·영·중·일·러·독·불·스) 실시간 채팅 번역, 와우 용어·게임 은어 사전 내장, 스팸 필터 지원. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | 내 캐릭터·대상·대상의 대상·주시·소환수·파티·공격대 통합 유닛프레임, 시전바, 위협 강조, 공격대 준비 점검 창. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | 물약·음식·귀환석·전문기술·직업 보조 스킬을 자동 분류해 보여주는 깔끔한 전투 안전 유틸리티 단축바. | `/bzub, /bzbar` |
