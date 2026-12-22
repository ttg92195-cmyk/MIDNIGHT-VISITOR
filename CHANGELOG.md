# CHANGELOG — MIDNIGHT VISITOR

> လုပ်ထားပြီးသား ပြင်ဆင်မှုတွေ မမေ့သွားအောင် မှတ်တမ်းတင်ထားတာပါ။
> Code-level verification: 2026-12-22 (Godot 4.8 headless test နဲ့အတူ စစ်ဆေးပြီး)

## ✅ ပြင်ဆင်ထားပြီးသား Feature များ (ကုဒ်ထဲ အတည်ပြုပြီး)

### ၁။ Main Menu title size fix
- ခေါင်းစဉ်ကို အလွန်ကြီးနေတဲ့ 100px text Label အစား logo texture နဲ့ ပြောင်းထားပါတယ်
- `mysterious_rv_text_transparent.png` — logo texture (`scripts/make_title_icon.py` နဲ့ ဖန်တီးထားတာ)
- `scenes/main_menu.tscn` → `Title_TextureRect` (660×222) ကို သုံးထားပြီး `TitleText` Label က `visible = false` ဖြစ်နေပါတယ်

### ၂။ Touch Controls visibility fix
- `scripts/systems/touch_controls.gd` — joystick/swipe/button layer
- Touch device မှာ gameplay အတွင်းမှသာ ပေါ်ပါတယ် (စတင်က `visible = false`၊ camera/game state ပေါ်မူတည်း `visible = active` ရှော့လို့ရတာ)
- Menu/desktop မှာ ပေါ်မနေအောင် လုပ်ထားပြီး gamepad panel အခြေအနေကိုလည်း စစ်ပါတယ်

### ၃။ Performance diagnostics toggle
- `scripts/systems/perf_metrics.gd` — FPS / frame time / draw calls / node count / RAM / VRAM overlay
- Autoload အနေနဲ့ မှတ်ထားပြီး — `project.godot` → `PerfMetrics="*res://scripts/systems/perf_metrics.gd"`
- Settings menu ထဲမှာ **"Performance Metrics (FPS)"** CheckButton (`MetricsControl`) နဲ့ ဘယ်-ဖွင့်-ဘယ်-ပိတ် လုပ်လို့ရပါတယ် (`scripts/systems/settings.gd` → `PerfMetrics.set_enabled()`)

---

## v1.2-alpha — 2026-12-22 (commit `9146ebc`, tag `v1.2-alpha`)

### Intro narration overhaul
- Skip hint — ဖုန်းမှာ "(Space)" ဖြုတ်ပြီး **"ကျော်ချင်ရင် မျက်နှာပြင် နှိပ်ပါ"** ပြပါတယ် (`scripts/intro_narration.gd`၊ `OS.has_feature("mobile")`)၊ desktop မှာ mouse click နဲ့လည်း ကျော်လို့ရပါတယ်
- ကြာချိန် — ~78s ကနေ **~40s** အထိ လျှော့ထားပါတယ် (section တစ်ခုကို ~2s typewriter reveal + ဖတ်ဖို့ အချိန်ခွာ)
- နောက်ခံ — အမဲရောင် အစား homescreen art ပုံနဲ့ **Ken Burns zoom** (40s ကြာ 1.0 → 1.12) + fade-in dim layer (`scenes/intro_narration.tscn` — `Background` / `Dim` nodes)
- `Scripts/` နဲ့ `scripts/` duplicate ဖြစ်နေတဲ့ `intro_narration.gd` နှစ်ဖိုင်လုံး sync လုပ်ထားပါတယ် (Linux/CI မှာ scene UID က စာလုံးကြီး copy ကို ရွေးတာမို့ — နှစ်ဖိုင်လုံး တူညီရမယ်)
- `scripts/` အောက်က စာလုံးသေး ဖိုင်တွေရဲ့ `.uid` files တွေ commit လုပ်ထားပါတယ် (invalid-UID warning များ ပျောက်စေဖို့)
- Headless test — `scripts/test_intro.gd` (Godot 4.8) — **ALL CHECKS PASSED**

---

## v1.2.1-alpha — 2026-12-22 (fix release)

### 🚨 GitHub push ထဲ လွတ်နေတဲ့ ပရောဂျက်ဖိုင်များ ပြန်ဖြည့်ခြင်း
- v1.2-alpha push (`9146ebc`) မှာ ပရောဂျက်ဖိုင် ၈၀ ကျော် ပါမလာတာ static check နဲ့ တွေ့ရပါတယ် — **v1.2-alpha APK မှာ gameplay scripts တွေ မပါလို့ game ဝင်ရင် ပျက်နိုင်ပါတယ်** (build ကတော့ success ပြခဲ့ပါတယ်)
- လွတ်နေတဲ့ ဖိုင်များ — `scenes/systems/` (audio_manager.tscn), `scenes/objects/`, `scenes/object_assets/` (phone, generator, sofa, wardrobe…), `scripts/enemy*.gd`, `scripts/player/` (player_controller, mechanics), `scripts/systems/` (audio_manager, game_manager, lights_manager), `scripts/map.gd`, `scripts/game_over.gd`, `scripts/game_win.gd` စသည်တို့
- Static verification — referenced-but-missing files ၄၉ ခု (tracked ဖိုင် ၃၄ ခုက ခေါ်ထားတာ) → ဖြည့်ပြီးနောက် ၂၃ ခု ကျန်ပါတယ် (ကျန်တာတွေက legacy scene `scenes/map.tscn` / development scene / dialogue_manager addon editor-only refs / escaped-quote false positive များဖြစ်ပြီး **shipped game flow** — menu → loading_screen → `main_map_v6.4.tscn` — အတွက် မသက်ဆိုင်ပါဘူး)
- အပိုအားသာချက် — original repo ကနေ ပါလာတဲ့ pre-existing error နှစ်ခု (`audio_manager` autoload မတွေ့ရှိ၊ `phone.tscn` broken ref) ကိုလည်း ဒီဖိုင်တွေ ပြည့်စုံလာတာကြောင့် အလိုအလျောက် ဖြေရှင်းသွားပါတယ်

---

## v1.1-alpha — အရင် release (GitHub tag `v1.1-alpha`)

- Mobile touch controls (joystick / swipe / buttons) — အပေါ်မှာ အတည်ပြုပြီးသား
- မြန်မာစာ UI / font (Noto Sans Myanmar)
- Main menu title fix — အပေါ်မှာ အတည်ပြုပြီးသား
- Performance metrics overlay — အပေါ်မှာ အတည်ပြုပြီးသား

## v1.0-alpha — ပထမဆုံး public build (GitHub tag `v1.0-alpha`)

- Initial MIDNIGHT VISITOR mobile build (Godot 4.8, GL Compatibility)

---

## Build / Release လုပ်ထုံးလုပ်နည်း

1. `main` branch ကို push လုပ်လိုက်တာနဲ့ GitHub Actions **"Build Android APK"** workflow က အလိုအလျောက် build ပါတယ် (`.github/workflows/build-android.yml`)
2. Build run page ရဲ့ **Artifacts** အောက်မှာ `MIDNIGHT_VISITOR-APK` ZIP ထဲမှာ Debug + Release APK ပါပါတယ်
3. Release တင်ဖို့ — artifact ZIP ကို ဒေါင်းလုပ်ဆွဲ → APK နှစ်ဖိုင် ထုတ် → GitHub **Releases** မှာ tag အသစ်နဲ့ တင်ပါ (ဥပမာ `v1.3-alpha`)
