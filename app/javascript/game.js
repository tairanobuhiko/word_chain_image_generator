import { romajiToHiraganaMap } from "romajiToHiraganaMap";
import { kanaMap } from "kana_conversion";
import { showFingerGuide, findGuideKey } from "finger_guide";
import { buildRomajiTable } from "romaji_table";
// 【グローバル変数】
let lastArrowElement = null; // 最後の矢印要素を管理するための変数
let usedWords = []; // これまでに入力された単語を保持する配列
let shareWords = [];
let restartOnAction = null;
const typingSound = new Audio("/sounds/typing_se.mp3");
typingSound.volume = 0.1;
const ngSound = new Audio("/sounds/ng_sound.mp3");
ngSound.volume = 0.1;
const waitingSound = new Audio("/sounds/waiting_se.mp3");
waitingSound.volume = 0.1;
let keyListenerAdded = false;
let isGenerating = false; // 画像生成の応答待ちか（連打による重複リクエストを防ぐ）
let isGenerated = false; // 今の単語で画像を作り終えたか（同じ単語での再生成を防ぐ）
const MIN_WORDS_FOR_IMAGE = 5; // 画像を作れるのは、ことばを 5 つ以上つないだとき（サーバーの GamesController::MIN_WORDS と同じ）
// メニューのスイッチの設定（効果音 #69、ナビゲートモード #86、1 文字のことば #89、辞書にないことば #113）。同じタブの中では、画面を移っても読み込み直しても覚えておき、
// タブを閉じると ON に戻る（sessionStorage はタブごとに分かれ、タブを閉じると消える）
const SE_SETTING_KEY = "seEnabled";
const NAVIGATE_SETTING_KEY = "navigateEnabled";
const SINGLE_CHAR_SETTING_KEY = "singleCharBlocked";
const UNKNOWN_WORD_SETTING_KEY = "unknownWordBlocked";
const TIME_LIMIT_SETTING_KEY = "timeLimitSeconds";
const TIME_LIMIT_CHOICES = [0, 10, 30, 60]; // 時間制限（#119）の秒数。0 は「なし」
const MIN_WORD_LENGTH_SETTING_KEY = "minWordLength";
const MIN_WORD_LENGTH_CHOICES = [0, 2, 3, 4, 5]; // 〇文字以上しばり（#120）の文字数。0 は「なし」
const WORD_THEME_SETTING_KEY = "wordThemeShown";
// しりとりのお題（#121）。ON のときは、ゲームの始めと「もういちど」のたびに 1 つランダムに出す。目標として見せるだけで、合わないことばも弾かない
const WORD_THEMES = ["どうぶつ", "たべもの", "くだもの", "やさい", "のりもの", "むし", "うみのいきもの", "おしごと", "いえにあるもの", "がっこうにあるもの"];
// defaultValue: まだ一度も切り替えていないときの値。お題（#121）だけは、はじめは OFF
function loadToggleSetting(key, defaultValue = true) {
  try {
    const saved = sessionStorage.getItem(key);
    return saved === null ? defaultValue : saved !== "false";
  } catch {
    return defaultValue; // 保存先が使えないブラウザでは、いつもはじめの値から始める
  }
}
function saveToggleSetting(key, value) {
  try {
    sessionStorage.setItem(key, String(value));
  } catch {
    // 保存先が使えないときは、この画面の中だけで切り替える
  }
}
let isSeEnabled = loadToggleSetting(SE_SETTING_KEY); // 効果音（タイピング音・NG の音）を鳴らすか
let isNavigateEnabled = loadToggleSetting(NAVIGATE_SETTING_KEY); // 続けて打てるキーを色で案内するか
let isSingleCharBlocked = loadToggleSetting(SINGLE_CHAR_SETTING_KEY); // 1 文字のことばを使えなくするか
let isUnknownWordBlocked = loadToggleSetting(UNKNOWN_WORD_SETTING_KEY); // 辞書にないことばを使えなくするか
let timeLimitSeconds = loadChoiceSetting(TIME_LIMIT_SETTING_KEY, TIME_LIMIT_CHOICES); // 1 つの単語を打つ時間制限（秒）。0 は「なし」
let minWordLength = loadChoiceSetting(MIN_WORD_LENGTH_SETTING_KEY, MIN_WORD_LENGTH_CHOICES); // 〇文字以上しばりの文字数。0 は「なし」
let isWordThemeShown = loadToggleSetting(WORD_THEME_SETTING_KEY, false); // お題を出すか（はじめは OFF）
let wordTheme = null; // 今のお題

// お題（#121）を出す。pickNew が true か、まだお題がないときは、一覧からランダムに選び直す。OFF のときは隠す
function showWordTheme(pickNew) {
  const element = document.getElementById("word-theme");
  if (!element) return;
  element.hidden = !isWordThemeShown;
  if (!isWordThemeShown) return;
  if (pickNew || wordTheme === null) {
    wordTheme = WORD_THEMES[Math.floor(Math.random() * WORD_THEMES.length)];
  }
  element.textContent = `おだい: ${wordTheme}`;
}

// 時間制限（#119）と〇文字以上しばり（#120）は ON / OFF ではなく数なので、別に読み書きする。はじめは 0（「なし」）
function loadChoiceSetting(key, choices) {
  try {
    const value = Number(sessionStorage.getItem(key));
    return choices.includes(value) ? value : 0;
  } catch {
    return 0;
  }
}
function saveChoiceSetting(key, value) {
  try {
    sessionStorage.setItem(key, String(value));
  } catch {
    // 保存先が使えないときは、この画面の中だけで切り替える
  }
}

document.addEventListener("turbo:load", setupGameListeners);

// 【メニューのスイッチ】効果音（#69）とナビゲートモード（#86）。どの画面のメニューにもあるので、ゲーム画面かどうかにかかわらず結びつける
// 切り替えは document で受け取る。画面の準備（turbo:load）より先に切り替えられても、取りこぼさないため
document.addEventListener("change", (event) => {
  if (event.target.id === "se-toggle") {
    isSeEnabled = event.target.checked;
    saveToggleSetting(SE_SETTING_KEY, isSeEnabled);
  } else if (event.target.id === "navigate-toggle") {
    isNavigateEnabled = event.target.checked;
    saveToggleSetting(NAVIGATE_SETTING_KEY, isNavigateEnabled);
    if (!isNavigateEnabled) clearRomajiNavigation(); // 打ち途中でも、その場で色を消す
  } else if (event.target.id === "single-char-toggle") {
    isSingleCharBlocked = event.target.checked;
    saveToggleSetting(SINGLE_CHAR_SETTING_KEY, isSingleCharBlocked);
  } else if (event.target.id === "unknown-word-toggle") {
    isUnknownWordBlocked = event.target.checked;
    saveToggleSetting(UNKNOWN_WORD_SETTING_KEY, isUnknownWordBlocked);
  } else if (event.target.id === "time-limit-select") {
    timeLimitSeconds = Number(event.target.value);
    saveChoiceSetting(TIME_LIMIT_SETTING_KEY, timeLimitSeconds);
    updateTypingTime(); // 残りの時間のバッジを、その場で出す・消す
  } else if (event.target.id === "min-word-length-select") {
    minWordLength = Number(event.target.value);
    saveChoiceSetting(MIN_WORD_LENGTH_SETTING_KEY, minWordLength);
  } else if (event.target.id === "word-theme-toggle") {
    isWordThemeShown = event.target.checked;
    saveToggleSetting(WORD_THEME_SETTING_KEY, isWordThemeShown);
    showWordTheme(isWordThemeShown); // ON にしたら、その場でお題を選んで出す
  }
});

// 画面を開いたら、スイッチの見た目を今の状態に合わせる
document.addEventListener("turbo:load", () => {
  const seToggle = document.getElementById("se-toggle");
  if (seToggle) seToggle.checked = isSeEnabled;
  const navigateToggle = document.getElementById("navigate-toggle");
  if (navigateToggle) navigateToggle.checked = isNavigateEnabled;
  const singleCharToggle = document.getElementById("single-char-toggle");
  if (singleCharToggle) singleCharToggle.checked = isSingleCharBlocked;
  const unknownWordToggle = document.getElementById("unknown-word-toggle");
  if (unknownWordToggle) unknownWordToggle.checked = isUnknownWordBlocked;
  const timeLimitSelect = document.getElementById("time-limit-select");
  if (timeLimitSelect) timeLimitSelect.value = String(timeLimitSeconds);
  const minWordLengthSelect = document.getElementById("min-word-length-select");
  if (minWordLengthSelect) minWordLengthSelect.value = String(minWordLength);
  const wordThemeToggle = document.getElementById("word-theme-toggle");
  if (wordThemeToggle) wordThemeToggle.checked = isWordThemeShown;
});

// #################################
//   ナビゲートモード（#86）
// #################################
// 打ち途中のローマ字（buffer）のあとに打つと、対応表のどれかのローマ字につながる文字の集まりを返す。何も打っていなければ空
// 例: "k" → a・i・u・e・o（か行）、y（きゃ行）、k（「っ」になる kk）
function nextRomajiKeys(buffer) {
  const keys = new Set();
  if (buffer === "") return keys;
  Object.keys(romajiToHiraganaMap).forEach((romaji) => {
    if (romaji.length > buffer.length && romaji.startsWith(buffer)) {
      keys.add(romaji[buffer.length]);
    }
  });
  return keys;
}

// 続けて打てるキーに色を付ける（色は押す指の色。style.css の「ナビゲートモード」）
function showRomajiNavigation(buffer) {
  const nextKeys = isNavigateEnabled ? nextRomajiKeys(buffer) : new Set();
  document.querySelectorAll("#keyboard-layout .key").forEach((key) => {
    key.classList.toggle("is-navigated", nextKeys.has(key.dataset.key));
  });
}

function clearRomajiNavigation() {
  showRomajiNavigation("");
}

// #################################
//   タイピングのタイム（#73）
// #################################
// 最初の文字を打ったときにスタートし、1 秒ずつ数え上げる。「ん」で終わったときと「画像生成」を押したときに止める
// キー入力の処理は最初の 1 回だけ登録されるので、状態はファイルの直下に置き、表示の要素は毎回 id で探す
let typingStartedAt = null; // スタートした時刻（ミリ秒）
let typingStoppedAt = null; // 止めた時刻（ミリ秒）
let lastWordAt = null; // 前に単語が足された時刻。単語ごとのタイムはここから数える
let typingTimer = null;
// 時間制限（#119）。辞書を確かめている単語があるうちは、時間切れにしない（Enter は時間内に押されている）
let pendingWordCount = 0;
let onTimeUp = null; // 時間切れのときの処理。ゲーム画面の準備で入れる

function elapsedSeconds(from, to) {
  return Math.floor((to - from) / 1000);
}

function updateTypingTime() {
  const typingTime = document.getElementById("typing-time");
  if (!typingTime) return;
  const now = typingStoppedAt ?? Date.now();
  const seconds =
    typingStartedAt === null ? 0 : elapsedSeconds(typingStartedAt, now);
  typingTime.textContent = `タイム: ${seconds}秒`;
  updateTimeLimit(now);
}

// 残りの時間のバッジを出し、時間切れならゲームを終える（#119）。前に単語が足されてから（1 つめはスタートから）数える
function updateTimeLimit(now) {
  const badge = document.getElementById("time-limit");
  if (!badge) return;
  badge.hidden = timeLimitSeconds === 0;
  if (timeLimitSeconds === 0) return;
  const remaining =
    lastWordAt === null
      ? timeLimitSeconds
      : Math.max(timeLimitSeconds - elapsedSeconds(lastWordAt, now), 0);
  badge.textContent = `のこり: ${remaining}秒`;
  badge.classList.toggle("is-urgent", lastWordAt !== null && remaining <= 3);
  const isRunning = typingStartedAt !== null && typingStoppedAt === null;
  if (isRunning && remaining === 0 && pendingWordCount === 0) onTimeUp?.();
}

function startTypingTime() {
  if (typingStartedAt !== null) return;
  typingStartedAt = Date.now();
  lastWordAt = typingStartedAt;
  // 1 秒ごとだと、表示が切り替わる時刻と秒の区切りがずれて遅れて見えるので、細かめに表示を更新する
  typingTimer = setInterval(updateTypingTime, 250);
}

function stopTypingTime() {
  if (typingStartedAt === null || typingStoppedAt !== null) return;
  typingStoppedAt = Date.now();
  clearInterval(typingTimer);
  updateTypingTime();
}

function resetTypingTime() {
  clearInterval(typingTimer);
  typingStartedAt = null;
  typingStoppedAt = null;
  lastWordAt = null;
  updateTypingTime();
}

// 前に単語が足されてから（1 つめはスタートから）何秒たったかを返し、区切りを今に動かす。まだスタートしていなければ null
// now: 単語の区切りの時刻。辞書を確かめてから足すとき（#113）は、確かめる待ち時間を入れないよう、Enter を押した時刻を渡す
function takeWordSeconds(now = Date.now()) {
  if (lastWordAt === null) return null;
  const seconds = elapsedSeconds(lastWordAt, now);
  lastWordAt = now;
  return seconds;
}

// #################################
//   今日あと何回画像を作れるか（#74）
// #################################
// 数と理由は、サーバーがゲーム画面（#remaining-count の data 属性）と画像生成の応答で渡す。言葉はここで組み立てる
let remainingCount = null; // 分からないときは null（ボタンを止めない）

function showRemaining({ count, reason }) {
  const element = document.getElementById("remaining-count");
  if (!element) return;
  remainingCount = count;
  if (count > 0) {
    element.textContent = `今日あと ${count} 回つくれるよ`;
  } else if (reason === "site") {
    element.textContent = "今日はみんなでたくさん作ったので、おしまい。また明日あそんでね";
  } else {
    element.textContent = "今日はもうつくれないよ。また明日あそんでね";
  }
}

// #################################
//   ゲームの終わりのスコア（#5）
// #################################
// 画面は打った記録を送り、点数・星・ひとこと・内訳はサーバー（Score モデル）が計算して返す
let missCount = 0; // 打ちまちがい（ローマ字にならない入力）の回数
let typedWordSeconds = []; // 秒数が分かった単語の、単語ごとの秒数
let scoreRequested = false; // このゲームのスコアをもう送ったか（1 回のゲームで 1 回だけ送る）
let lastScore = null; // サーバーから返ってきたスコア

function resetScore() {
  missCount = 0;
  typedWordSeconds = [];
  scoreRequested = false;
  lastScore = null;
  renderScore();
}

// スコアの置き場所（「ん」で終わったときのポップアップと、画像のモーダル画面）に、今のスコアを出す
function renderScore() {
  document.querySelectorAll(".game-score").forEach((container) => {
    container.replaceChildren();
    if (!lastScore) return;
    const addLine = (tag, className, text) => {
      const element = document.createElement(tag);
      element.className = className;
      element.textContent = text;
      container.appendChild(element);
      return element;
    };
    addLine("p", "score-points", `${lastScore.points}点`);
    const stars = addLine(
      "p",
      "score-stars",
      "★".repeat(lastScore.stars) + "☆".repeat(3 - lastScore.stars)
    );
    stars.setAttribute("aria-label", `星 ${lastScore.stars} つ（3 つのうち）`);
    addLine("p", "score-message", lastScore.message);
    const breakdown = addLine("ul", "score-breakdown", "");
    lastScore.breakdown.forEach(({ label, detail, points }) => {
      const item = document.createElement("li");
      item.textContent = `${label} ${detail ? `${detail} = ` : ""}${points}点`;
      breakdown.appendChild(item);
    });
    if (lastScore.guest) {
      addLine("p", "score-note", "ログインすると、スコアのきろくがのこるよ");
    }
  });
}

// かな入力モード（日本語 IME）で変換中のキーか（#93）。変換中のキーは、こちらで入力欄に書き足さず IME に任せる
// 変換中に入力欄を書きかえると、変換中の文字がいったん確定され、打つたびに同じ文字が何度も入るため
// Chrome では、変換が始まる最初のキーが keyCode 229 のまま「a」などの文字として伝わることがある
function isImeComposing(event) {
  return event.isComposing || event.keyCode === 229 || event.key === "Process";
}

// 辞書にあることばかを、サーバーに聞く（#113）。確かめられないとき（通信の失敗など）は、遊べなくならないよう通す
async function wordExists(word) {
  try {
    const response = await fetch(`/words/check?word=${encodeURIComponent(word)}`);
    if (!response.ok) return true;
    return (await response.json()).exists;
  } catch {
    return true;
  }
}

// できた画像のモーダル画面（#68）が開いているか
function isImageModalOpen() {
  return document.getElementById("image-modal")?.open === true;
}

function setupGameListeners() {
  const gamePageElement = document.getElementsByClassName(
    "word-chain-status-heading"
  );
  if (gamePageElement.length === 0) {
    return;
  }
  // 画面を移る途中などで、同じ画面に turbo:load がもう一度来ても、二重に準備しない（#83）
  // 二重に準備すると、空のバッジ（小さな円）が増え、キーボードの処理も二重に付いて 1 回で 2 文字入る
  // 印は属性ではなく JS の値で持つ。属性だと Turbo が保存する写しにも残り、写しから見せた画面で準備できなくなるため
  const typingGame = document.getElementById("typing-game");
  if (typingGame.gameInitialized) return;
  typingGame.gameInitialized = true;
  let romajiInput = ""; // ローマ字入力を蓄積する変数
  const typingInput = document.getElementById("typing-input");
  typingInput.value = "";
  lastArrowElement = null;
  usedWords = []; // これまでに入力された単語を保持する配列
  shareWords = [];
  resetScore();
  const remainingElement = document.getElementById("remaining-count");
  remainingCount = null;
  if (remainingElement) {
    showRemaining({
      count: Number(remainingElement.dataset.count),
      reason: remainingElement.dataset.reason || null,
    });
  }
  restartOnAction = null;
  isGenerating = false;
  isGenerated = false;
  // ローカルストレージから現在のサウンド設定を読み込む
  const savedSoundSetting = localStorage.getItem("waitingSoundSetting");
  if (savedSoundSetting) {
    document
      .querySelectorAll(
        `input[name="waitingSound"][value="${savedSoundSetting}"]`
      )
      .forEach((input) => {
        input.checked = true;
      });
    updateWaitingSound(savedSoundSetting);
  }
  document.querySelectorAll('input[name="waitingSound"]').forEach((input) => {
    input.addEventListener("change", function () {
      localStorage.setItem("waitingSoundSetting", this.value);
      updateWaitingSound(this.value);
    });
  });

  function updateWaitingSound(setting) {
    switch (setting) {
      case "raise":
        waitingSound.src = "/sounds/call-or-raise.mp3";
        break;
      case "call":
        waitingSound.src = "/sounds/waiting_se.mp3";
        break;
    }
    waitingSound.load();
  }

  function showModal() {
    if (!localStorage.getItem("modalShown")) {
      toggleHowToPlayPopup(true); // あそびかたポップアップの表示
      localStorage.setItem("modalShown", true);
    }
  }
  showModal();
  updateGenerateImageButtonState();
  // 「ローマ字対応表」ボタンと閉じるボタンのイベントリスナー設定
  document
    .getElementById("show-romaji-map")
    .addEventListener("click", () => toggleRomajiMapPopup(true));
  document
    .getElementById("close-romaji-map")
    .addEventListener("click", () => toggleRomajiMapPopup(false));
  document
    .getElementById("close-icon")
    .addEventListener("click", () => toggleRomajiMapPopup(false));
  document
    .getElementById("close-how-to-play-icon")
    .addEventListener("click", () => toggleHowToPlayPopup(false));
  document
    .getElementById("close-how-to-play")
    .addEventListener("click", () => toggleHowToPlayPopup(false));
  // 遊び方表示トリガーボタンのイベントリスナー設定
  document
    .getElementById("show-how-to-play")
    .addEventListener("click", () => toggleHowToPlayPopup(true));
  const restartAlwaysButton = document.getElementById("restart-game-always");
  restartAlwaysButton.addEventListener("click", () => {
    restartGame();
    romajiInput = "";
    clearRomajiNavigation();
  });

  // 単語数カウンタの要素を作成。Turbo が保存した写しから見せた画面には前のバッジが残っているので、消してから作る（#83）
  document
    .querySelectorAll("#word-count, #typing-time, #time-limit, #word-theme")
    .forEach((badge) => badge.remove());
  const wordCountContainer = document.createElement("div");
  wordCountContainer.id = "word-count";
  document.getElementById("word-chain-status").before(wordCountContainer);
  updateWordCount();

  // タイムの要素を、単語数カウンタの隣に作成（#73）
  const typingTimeContainer = document.createElement("div");
  typingTimeContainer.id = "typing-time";
  wordCountContainer.after(typingTimeContainer);
  // 時間制限の残りの時間（#119）を、タイムの隣に作成。「なし」のときは隠す
  const timeLimitContainer = document.createElement("div");
  timeLimitContainer.id = "time-limit";
  typingTimeContainer.after(timeLimitContainer);
  resetTypingTime();
  // お題（#121）を、バッジの下・しりとりフィールドの上に作り、ゲームの始めに選ぶ
  const wordThemeContainer = document.createElement("div");
  wordThemeContainer.id = "word-theme";
  document.getElementById("word-chain-status").before(wordThemeContainer);
  showWordTheme(true);
  // 時間切れ（#119）になったら、NG の音を鳴らしてゲームを終える
  onTimeUp = () => {
    playNgSound();
    gameOver("time-up");
  };

  // フィードバックメッセージを表示する関数
  // 知らせをキーボードの上に 2 秒出す（#88）。kind は "typo"（打ちまちがい・赤）か "rule"（しりとりの決まり・オレンジ）
  // 続けて出たときは前の知らせを消し、新しい知らせの 2 秒を数え直す
  let feedbackTimer = null;
  function showFeedback(msg, kind = "rule") {
    const feedbackMessage = document.getElementById("feedback-message");
    clearTimeout(feedbackTimer);
    feedbackMessage.classList.remove("is-shown");
    void feedbackMessage.offsetWidth; // ふくらむ動きを、はじめからやり直す
    feedbackMessage.textContent = msg;
    feedbackMessage.dataset.kind = kind;
    feedbackMessage.classList.add("is-shown");
    feedbackTimer = setTimeout(() => {
      feedbackMessage.classList.remove("is-shown");
      feedbackMessage.textContent = "";
    }, 2000);
  }

  // ローマ字からひらがなへの変換を試みる関数
  function convertRomajiToHiragana(romaji) {
    // 'n'に続く母音の定義
    const vowels = ["a", "i", "u", "e", "o"];

    if (romaji === "n") {
      // 「n」の後にさらなる入力を待つ
      return { match: "", remainder: "n" };
    } else if (romaji.startsWith("n")) {
      // 'n'に続く文字が母音であれば、直接変換
      if (vowels.includes(romaji[1])) {
        const potentialMatch = "n" + romaji[1]; // 'na', 'ni', 'nu', 'ne', 'no'
        if (romajiToHiraganaMap[potentialMatch]) {
          return {
            match: romajiToHiraganaMap[potentialMatch],
            remainder: romaji.substring(2),
          };
        }
      }
      // 'ny'に続く場合、拗音の入力を待つ
      else if (
        romaji[1] === "y" &&
        !romajiToHiraganaMap[romaji.substring(0, 3)]
      ) {
        return { match: "", remainder: romaji };
      }
      // 'n'のみで、マップに存在しない場合は「ん」として扱う
      else if (!romajiToHiraganaMap[romaji] && romaji.length === 2) {
        return { match: "ん", remainder: romaji.substring(1) };
      }
    }

    // 4文字マッピングの対応
    if (romaji.length >= 4 && romajiToHiraganaMap[romaji.substring(0, 4)]) {
      return {
        match: romajiToHiraganaMap[romaji.substring(0, 4)],
        remainder: romaji.substring(4),
      };
    }

    for (let i = romaji.length; i > 0; i--) {
      const subRomaji = romaji.substring(0, i);
      if (romajiToHiraganaMap[subRomaji]) {
        return {
          match: romajiToHiraganaMap[subRomaji],
          remainder: romaji.substring(i),
        };
      }
    }

    // 特に「n」が最後にある場合の処理
    if (romaji.endsWith("n")) {
      return { match: "ん", remainder: "" };
    }

    return { match: "", remainder: romaji };
  }

  // #################################
  //    しりとりのルールチェックを行う関数
  // #################################
  // 平仮名またはカタカナを統一的に扱うための関数
  function normalizeKana(word) {
    return [...word].map((char) => kanaMap[char] || char).join("");
  }

  function isValidShiritoriWord(word) {
    // 足せるのは、ひらがな・カタカナ・「ー」だけ（#95）。スマホの OS のキーボードや貼り付けで、漢字や英字が入ったときに弾く
    // 画像生成の前に、サーバーも同じ決まりで確かめている（games_controller.rb の KANA_WORD）
    if (!/^[ぁ-ゖァ-ヺー]+$/.test(word.trim())) {
      playNgSound();
      showFeedback("ひらがなか カタカナで うってね");
      return false;
    }

    // 入力された単語を平仮名に正規化
    let normalizedInput = normalizeKana(word);
    // 既に使われた単語リストを平仮名に正規化
    let normalizedUsedWords = usedWords.map((w) => normalizeKana(w));

    // 正規化された単語が既に使用されたかチェック
    if (normalizedUsedWords.includes(normalizedInput)) {
      playNgSound();
      showFeedback("もう使われたフレーズだよ！");
      return false;
    }

    // 前回の単語の最終文字または拗音を取得（平仮名に正規化）
    let lastWord =
      normalizedUsedWords.length > 0
        ? normalizedUsedWords[normalizedUsedWords.length - 1]
        : "";
    let lastChar = lastWord.slice(-1);
    if (lastChar === "ー") {
      lastChar = lastWord.slice(-2, -1);
    }
    let isMiniStr = /ぁ|ぃ|ぅ|ぇ|ぉ|ゃ|ゅ|ょ|っ/.test(lastChar);

    if (isMiniStr) {
      lastChar = lastWord.slice(-2, -1);
    }
    isMiniStr = /ぁ|ぃ|ぅ|ぇ|ぉ|ゃ|ゅ|ょ|っ/.test(lastChar);
    if (isMiniStr) {
      lastChar = lastWord.slice(-3, -1);
    }

    // 拗音で終わる場合、拗音で次の単語を開始する必要がある
    let yoonEnd = "";
    if (!isMiniStr) {
      yoonEnd = lastWord.slice(-2);
    } else {
      yoonEnd = lastWord.slice(-3, -1);
    }
    let isYoon =
      /きゃ|きゅ|きょ|しゃ|しゅ|しょ|しぇ|ちゃ|ちゅ|ちょ|にゃ|にゅ|にょ|ひゃ|ひゅ|ひょ|ふぁ|ふぃ|ふゅ|ふぇ|ふぉ|みゃ|みゅ|みょ|りゃ|りゅ|りょ|ぎゃ|ぎゅ|ぎょ|じゃ|じゅ|じょ|びゃ|びゅ|びょ|ぴゃ|ぴゅ|ぴょ|てぃ|でぃ|てゃ|でゃ|てゅ|でゅ|てょ|でょ|てぇ|でぇ/.test(
        yoonEnd
      );

    if (
      normalizedUsedWords.length > 0 &&
      !(
        (isYoon && normalizedInput.startsWith(yoonEnd)) ||
        (!isYoon && normalizedInput.startsWith(lastChar))
      )
    ) {
      playNgSound();
      showFeedback(
        isYoon ? `「${yoonEnd}」で始めてね！` : `「${lastChar}」から始めてね！`
      );
      return false;
    }

    // 1 文字のことば（め、メ、ん、ー、っ など）は使えない（#89、メニューで付け外し）
    // しりとりがつながるかを先に確かめ、「ん」1 文字もゲーム終了より先にここで弾く
    if (isSingleCharBlocked && [...normalizedInput.trim()].length === 1) {
      playNgSound();
      showFeedback("1 文字のことばは つかえないよ！");
      return false;
    }

    // 〇文字以上しばり（#120、メニューで選ぶ）。書いた文字の数で数える（小さい字や「ー」も 1 文字）
    if (minWordLength > 0 && [...normalizedInput.trim()].length < minWordLength) {
      playNgSound();
      showFeedback(`${minWordLength} 文字いじょうの ことばを つかってね！`);
      return false;
    }

    return true;
  }

  // 「return」キーがクリックされた場合の処理
  // 辞書を確かめる（#113）のはサーバーの返事を待つので、Enter で来た単語は順番待ちの列に入れ、前の単語が終わってから同じ順に確かめて足す
  // 待っている間に次の単語の Enter を押しても、その単語を捨てず、前の単語を足したあとのしりとりで確かめる
  let wordQueue = Promise.resolve();
  function addPhraseAndArrow(phrase) {
    const enteredAt = Date.now(); // 単語ごとのタイムは、Enter を押した時刻で区切る
    pendingWordCount += 1;
    wordQueue = wordQueue
      .then(() => submitWord(phrase, enteredAt))
      .finally(() => {
        pendingWordCount -= 1;
      });
    return wordQueue;
  }

  async function submitWord(phrase, enteredAt) {
    // 入力された単語がしりとりのルールに適合しているかチェック
    if (!isValidShiritoriWord(phrase)) return;

    // 辞書にないことばは使えない（#113、メニューで付け外し）。しりとりの決まりのあと、「ん」で終わる確かめより先に確かめる
    if (isUnknownWordBlocked) {
      const exists = await wordExists(phrase);
      if (!exists) {
        playNgSound();
        showFeedback("じしょに ない ことばかも？");
        return;
      }
    }

    if (normalizeKana(phrase).endsWith("ん")) {
      playNgSound();
      gameOver();
    }

    // 単語を使用済み配列に追加（正規化してから追加）
    usedWords.push(normalizeKana(phrase));
    shareWords.push(phrase);
    isGenerated = false; // 単語が増えたので、また画像を作れる
    updateGenerateImageButtonState();

    // 最後に追加された矢印があれば、それを表示する
    if (lastArrowElement) {
      lastArrowElement.style.display = "inline-block"; // CSSで非表示にしていた場合
    }

    // フレーズの追加
    const wordChainStatus = document.getElementById(
      "word-chain-status-container"
    ); // しりとり状況表示領域の要素
    const phraseElement = document.createElement("div");
    phraseElement.textContent = phrase;
    phraseElement.className = "word-item";
    // その単語を何秒で打てたかを、単語の下に小さく出す（#73）
    const wordSeconds = takeWordSeconds(enteredAt);
    if (wordSeconds !== null) {
      typedWordSeconds.push(wordSeconds); // スコアの「はやうち」に使う（#5）
      const wordTime = document.createElement("span");
      wordTime.className = "word-time";
      wordTime.textContent = `${wordSeconds}秒`;
      phraseElement.appendChild(wordTime);
    }
    wordChainStatus.appendChild(phraseElement);

    // 新しい矢印の作成（ただし表示はしない）
    const arrowElement = document.createElement("div");
    arrowElement.textContent = "▶︎";
    arrowElement.className = "arrow-item";
    arrowElement.style.display = "none"; // 最初は表示しない
    wordChainStatus.appendChild(arrowElement);

    // 最後の矢印要素を更新
    lastArrowElement = arrowElement;
    wordChainStatus.scrollLeft = wordChainStatus.scrollWidth;

    // 単語数カウンタを更新
    updateWordCount();
  }

  document
    .getElementById("keyboard-layout")
    .addEventListener("click", (event) => {
      if (event.target.classList.contains("key")) {
        playTypingSound(); // タイピングサウンドを再生
        showFingerGuide(event.target); // 押したキーを担当する指を光らせる
      }
      if (
        event.target.classList.contains("key") &&
        !["shift"].includes(event.target.textContent.toLowerCase())
      ) {
        const keyValue = event.target.textContent.toLowerCase();
        if (keyValue === "delete") {
          romajiInput = romajiInput.slice(0, -1);
          typingInput.value = typingInput.value.slice(0, -1);
        } else if (keyValue === "return") {
          // 「return」キーがクリックされた場合、しりとり状況を更新
          if (typingInput.value.trim().length > 0) {
            // 空でない入力がある場合のみ処理
            addPhraseAndArrow(typingInput.value); // フレーズと矢印の追加
            typingInput.value = ""; // typing-input内の入力文字をリセット
            romajiInput = ""; // ローマ字入力もリセット
          }
        } else if (keyValue === "space") {
          // スペースキーがクリックされた場合、カナのトグルを実行
          typingInput.value = toggleKana(typingInput.value);
        } else {
          startTypingTime(); // 最初の文字でタイムを数え始める（#73）
          romajiInput += keyValue;
          let { match, remainder } = convertRomajiToHiragana(romajiInput);

          if (match) {
            typingInput.value += match;
            romajiInput = remainder;
          } else if (
            remainder.length === 3 &&
            !romajiToHiraganaMap[remainder]
          ) {
            const waitingForMoreInput =
              /^(kky|ssy|tty|ccy|cch|hhy|mmy|rry|ssh|cch)$/.test(remainder);
            if (!waitingForMoreInput) {
              // 不適切な入力をユーザーに通知
              playNgSound();
              showFeedback("NG!", "typo");
              missCount += 1; // スコアの「まちがい」に数える（#5）
              romajiInput = ""; // 入力をリセット
            }
          }
        }
      }
      showRomajiNavigation(romajiInput); // 続けて打てるキーを案内する（#86）
    });

  // 【物理キーボードとの連動】
  function setupKeyListener() {
    function handleKeyDown(event) {
      // できた画像のモーダル画面が開いている間は、しりとりの入力に入れない（#68）
      if (isImageModalOpen()) return;
      // メニューの中の操作（効果音のスイッチなど）のキーも、しりとりの入力に入れない（#69）
      if (event.target.closest?.("#js-global-navigation")) return;
      // かな入力モードで変換中のキーは、IME に任せる（#93）
      if (isImeComposing(event)) return;
      const typingInput = document.getElementById("typing-input");
      if (
        event.key.length === 1 ||
        event.key === "Backspace" ||
        event.key === "Enter"
      ) {
        playTypingSound(); // タイピングサウンドを再生
      }
      showFingerGuide(findGuideKey(event)); // 押したキーを担当する指を光らせる
      if (event.key === "Backspace") {
        // Backspaceが押された場合の処理
        romajiInput = romajiInput.slice(0, -1);
        typingInput.value = typingInput.value.slice(0, -1);
        event.preventDefault(); // フォームの送信を防ぐ
      } else if (event.key === "Enter") {
        // Enterが押された場合の処理
        if (typingInput.value.trim().length > 0) {
          addPhraseAndArrow(typingInput.value);
          typingInput.value = "";
          romajiInput = "";
        }
        event.preventDefault(); // フォームの送信を防ぐ
      } else {
        // 英字キーが押された場合の処理
        const key = event.key.toLowerCase();
        // 特定のキー(コントロールキーなど)を無視
        if (key.length === 1 && key.match(/[a-z]/i)) {
          startTypingTime(); // 最初の文字でタイムを数え始める（#73）
          romajiInput += key;
          let { match, remainder } = convertRomajiToHiragana(romajiInput);
          if (match) {
            typingInput.value += match;
            romajiInput = remainder;
          } else if (
            remainder.length === 3 &&
            !romajiToHiraganaMap[remainder]
          ) {
            const waitingForMoreInput =
              /^(kky|ssy|tty|ccy|cch|ffy|hhy|ppy|mmy|rry|ssh|cch)$/.test(
                remainder
              );
            if (!waitingForMoreInput) {
              // 不適切な入力をユーザーに通知
              playNgSound();
              showFeedback("NG!", "typo");
              missCount += 1; // スコアの「まちがい」に数える（#5）
              romajiInput = ""; // 入力をリセット
            }
          }

          // 英字キーのデフォルトの入力処理をキャンセル
          event.preventDefault();
        }

        if (key === "-") {
          startTypingTime();
          event.preventDefault(); // デフォルトのイベントをキャンセル
          typingInput.value += "ー";
        }
      }

      // 物理キーボードのキー入力をハイライト
      const virtualKeyElement = document.querySelector(
        `.key[data-key="${event.key.toLowerCase()}"]`
      );
      if (virtualKeyElement) {
        virtualKeyElement.classList.add("active");
      }
      showRomajiNavigation(romajiInput); // 続けて打てるキーを案内する（#86）
    }

    if (!keyListenerAdded) {
      document.addEventListener("keydown", handleKeyDown);
      keyListenerAdded = true; // イベントリスナーが登録されたことをフラグでマーク
    }
  }
  setupKeyListener();

  document.addEventListener("keyup", (event) => {
    // キーが離されたときのハイライト削除
    const key = event.key;
    const virtualKeyElement = document.querySelector(
      `.key[data-key="${key.toLowerCase()}"]`
    );
    if (virtualKeyElement) {
      virtualKeyElement.classList.remove("active");
    }
  });

  // スペースキー押下時のイベントリスナー
  document.addEventListener("keydown", function (event) {
    // モーダル画面（#68）やメニュー（#69）の中の space は、ボタンやスイッチを押すために使うので、かなの切り替えに使わない
    if (isImageModalOpen() || event.target.closest?.("#js-global-navigation")) return;
    // かな入力モードで変換中の space は、漢字への変換に使うので、かなの切り替えに使わない（#93）
    if (isImeComposing(event)) return;
    if (event.key === " ") {
      // スペースキーが押された場合
      const currentText = typingInput.value;
      const toggledText = toggleKana(currentText);
      typingInput.value = toggledText; // 変換後のテキストを入力フィールドに設定
      event.preventDefault(); // スペースキーのデフォルトの動作（スペースの挿入）を防ぐ
    }
  });

  // 単語数カウンタを更新する関数
  function updateWordCount() {
    const wordCount = usedWords.length; // 使用された単語の数
    const wordCountContainer = document.getElementById("word-count");
    wordCountContainer.textContent = `現在の単語数: ${wordCount}`;
  }

  function toggleKana(text) {
    // ひらがなとカタカナの対応表
    const hiragana =
      "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽぁぃぅぇぉゃゅょっゔ";
    const katakana =
      "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲンガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポァィゥェォャュョッヴ";

    let convertedText = "";
    for (let i = 0; i < text.length; i++) {
      const char = text[i];
      if (hiragana.includes(char)) {
        // ひらがなからカタカナへ変換
        const index = hiragana.indexOf(char);
        convertedText += katakana[index];
      } else if (katakana.includes(char)) {
        // カタカナからひらがなへ変換
        const index = katakana.indexOf(char);
        convertedText += hiragana[index];
      } else {
        // その他の文字はそのまま
        convertedText += char;
      }
    }
    return convertedText;
  }

  // #########################
  //     SE（効果音）の再生
  // #########################
  // SEを再生する関数（既存のplayNgSound関数に変更を加える）
  function playNgSound() {
    if (!isSeEnabled) return; // SEがOFFの場合はここで処理を終了
    ngSound.play().catch((e) => console.error("Audio play failed:", e));
  }

  function playTypingSound() {
    if (!isSeEnabled) return; // SEがOFFの場合は再生しない
    typingSound.currentTime = 0; // サウンドを最初から再生
    typingSound.play().catch((e) => console.error("Audio play failed:", e));
  }

  function playWaitingSound(playback) {
    if (!isSeEnabled) return; // SEがOFFの場合は再生しない
    if (playback) {
      waitingSound.currentTime = 0; // サウンドを最初から再生
      waitingSound.loop = true; // ループを有効化
      waitingSound.play().catch((e) => console.error("Audio play failed:", e));
    } else {
      waitingSound.pause();
      waitingSound.currentTime = 0;
      waitingSound.loop = false;
    }
  }

  // #################################
  //       ゲーム終了時の処理
  // #################################

  // 画像生成のイベントリスナーとして使用する名前付き関数
  function handleGenerateImageClick() {
    // ポップアップを閉じる
    document.getElementById("game-over-popup").style.display = "none";
    // 画像生成を開始する
    sendWordsToBackend();
  }

  // ゲームの終わり（「ん」で終わったとき、「画像生成」を押したとき）に、スコアを送って出す（#5）
  function finishGame() {
    if (scoreRequested || shareWords.length === 0) return;
    scoreRequested = true;
    fetch("/scores", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token":
          document.querySelector('meta[name="csrf-token"]')?.content ?? "",
      },
      body: JSON.stringify({
        word_count: shareWords.length,
        char_count: shareWords.reduce((sum, word) => sum + [...word].length, 0),
        word_seconds: typedWordSeconds,
        miss_count: missCount,
      }),
    })
      .then((response) => (response.ok ? response.json() : null))
      .then((score) => {
        lastScore = score;
        renderScore();
      })
      .catch((error) => console.error("スコアを出せませんでした:", error));
  }

  // reason: 終わったわけ。"time-up" は時間切れ（#119）、それ以外は「ん」で終わった
  function gameOver(reason) {
    document.getElementById("game-over-message").innerHTML =
      reason === "time-up"
        ? "ゲーム終了！<br>時間切れ！"
        : "ゲーム終了！<br>最後の文字が「ん」で終わってるよ！";
    stopTypingTime(); // 「ん」で終わったら、タイムを止める（#73）
    // gameOver は、「ん」で終わる単語をしりとりに足す前に呼ばれる。足し終えてからスコアを送る（#5）
    queueMicrotask(finishGame);
    const gameOverPopup = document.getElementById("game-over-popup");
    gameOverPopup.style.display = "flex"; // ポップアップを表示

    // 「画像生成」ボタンに対するイベントリスナー
    const generateImageButton = document.getElementById(
      "generate-image-after-game"
    );
    // ゲーム画面の「画像生成」と同じ決まりで押せるかを決める（#123）。gameOver は「ん」で終わる単語を足す前に呼ばれるので、足し終えてから決める
    queueMicrotask(updateGameOverGenerateButton);

    generateImageButton.removeEventListener("click", handleGenerateImageClick);
    generateImageButton.addEventListener("click", handleGenerateImageClick);

    const restartButton = document.getElementById("restart-game");
    restartButton.focus(); // リスタートボタンにフォーカスをあてる
    // クリックまたはEnterキー押下でリスタートするイベントリスナーを追加
    restartOnAction = function (event) {
      if (event.type === "keydown" && isImageModalOpen()) return;
      if (
        event.type === "click" ||
        (event.type === "keydown" && event.key === "Enter")
      ) {
        restartGame();
        romajiInput = "";
        clearRomajiNavigation();
        // イベントリスナーを削除
        restartButton.removeEventListener("click", restartOnAction);
        document.removeEventListener("keydown", restartOnAction);
      }
    };

    restartButton.addEventListener("click", restartOnAction);
    document.addEventListener("keydown", restartOnAction);
  }

  // #################################
  //       ゲームをリスタートする関数
  // #################################
  function restartGame() {
    const gameOverPopup = document.getElementById("game-over-popup");
    gameOverPopup.style.display = "none"; // ポップアップを非表示

    // イベントリスナーの削除
    const restartButton = document.getElementById("restart-game");
    restartButton.removeEventListener("click", restartOnAction);
    document.removeEventListener("keydown", restartOnAction);

    // ゲームの状態を初期化
    const container = document.getElementById("generated-image-container");
    const downloadButtons = document.getElementsByClassName("download-button");
    const shareButtons = document.getElementsByClassName("share-button");
    container.innerHTML = "";
    document.getElementById("typing-input").value = "";
    usedWords = [];
    shareWords = [];
    if (lastArrowElement) {
      lastArrowElement.style.display = "none"; // 最後の矢印を非表示に
      lastArrowElement = null;
    }
    if (downloadButtons[0]) {
      // 存在チェック
      downloadButtons[0].parentNode.removeChild(downloadButtons[0]);
    }
    if (shareButtons[0]) {
      // 存在チェック
      shareButtons[0].parentNode.removeChild(shareButtons[0]);
    }

    // しりとりの状況を表示するコンテナをクリア
    const wordChainStatus = document.getElementById(
      "word-chain-status-container"
    );
    while (wordChainStatus.firstChild) {
      wordChainStatus.removeChild(wordChainStatus.firstChild);
    }
    stopGeneratingMessage();
    resetTypingTime();
    showWordTheme(true); // 「もういちど」のたびに、お題を選び直す（#121）
    resetScore();
    closeImageModal();
    document.getElementById("show-image-button").hidden = true;
    isGenerated = false;
    updateGenerateImageButtonState();
    updateWordCount();
  }

  // #################################
  //   できた画像を見せるモーダル画面（#68）
  // #################################
  const imageModal = document.getElementById("image-modal");

  function openImageModal() {
    if (!imageModal.open) imageModal.showModal();
  }

  function closeImageModal() {
    if (imageModal.open) imageModal.close();
  }

  document
    .getElementById("close-image-modal")
    .addEventListener("click", closeImageModal);
  // モーダル画面の外側（背景）を押したときも閉じる。背景を押すと、event.target が dialog 自身になる
  imageModal.addEventListener("click", (event) => {
    if (event.target === imageModal) closeImageModal();
  });
  document
    .getElementById("show-image-button")
    .addEventListener("click", openImageModal);

  // 画像の生成中に出す言葉（#71）。待っている間、数秒ごとに入れ替える
  const GENERATING_MESSAGES = [
    "絵をかいているよ…",
    "しりとりのことばをならべているよ…",
    "色をぬっているよ…",
    "もうすこしでできるよ…",
  ];
  const GENERATING_MESSAGE_INTERVAL = 4000; // 言葉を入れ替える間隔（ミリ秒）
  const GENERATING_ESTIMATE_SECONDS = 30; // 待ち時間の目安（本番の待ち時間から決める）
  let generatingMessageTimer = null;

  // 入れ替わる言葉は読み上げると 4 秒ごとにしゃべり続けるので、読み上げソフトには目安の文だけを伝える
  function showGeneratingMessage(container) {
    container.innerHTML = `
      <div class="generating" role="status">
        <div class="loader"></div>
        <p class="generating-message" aria-hidden="true">${GENERATING_MESSAGES[0]}</p>
        <p class="generating-estimate">絵ができるまで${GENERATING_ESTIMATE_SECONDS}秒くらいかかるよ</p>
      </div>
    `;
    let index = 0;
    stopGeneratingMessage();
    generatingMessageTimer = setInterval(() => {
      index = (index + 1) % GENERATING_MESSAGES.length;
      const message = container.querySelector(".generating-message");
      if (message) message.textContent = GENERATING_MESSAGES[index];
    }, GENERATING_MESSAGE_INTERVAL);
  }

  function stopGeneratingMessage() {
    clearInterval(generatingMessageTimer);
    generatingMessageTimer = null;
  }

  function sendWordsToBackend() {
    if (isGenerating || isGenerated) return;
    stopTypingTime(); // 「画像生成」を押したら、タイムを止める（#73）
    finishGame();
    isGenerating = true;
    updateGenerateImageButtonState();
    const container = document.getElementById("generated-image-container");
    showGeneratingMessage(container);
    // 前に作った画像のボタンは、新しい画像の生成中には出さない
    document
      .querySelectorAll(
        "#image-modal .download-button, #image-modal .share-button, #image-modal .image-style-note"
      )
      .forEach((button) => button.remove());
    document.getElementById("show-image-button").hidden = true;
    openImageModal(); // 押した時点でモーダル画面を開き、その中で待ってもらう
    playWaitingSound(true);
    // しりとり結果の単語の配列をJSON形式でバックエンドに送信
    fetch("/games/create", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        // ほかのサイトからの送信と区別するため、CSRF トークンを付ける（確認を切ったテスト環境では meta タグがない）
        "X-CSRF-Token":
          document.querySelector('meta[name="csrf-token"]')?.content ?? "",
      },
      // 選んだ画風（#111）も送る。「おまかせ」のときは random
      body: JSON.stringify({
        words: shareWords,
        style: document.getElementById("image-style")?.value,
      }),
    })
      .then((response) => response.json())
      .then((data) => {
        stopGeneratingMessage();
        if (data.remaining) showRemaining(data.remaining); // 失敗や上限のときも、今の残りの回数に合わせる
        playWaitingSound(false);
        if (data.error) {
          throw new Error(data.error);
        }
        isGenerating = false;
        isGenerated = true;
        updateGenerateImageButtonState();
        container.innerHTML = ""; // ローディングインジケーターをクリア

        // バックエンドから返された画像データを表示
        const imageElement = document.createElement("img");
        imageElement.src = `data:image/jpeg;base64,${data.image}`;
        container.appendChild(imageElement); // コンテナに画像を追加
        // どの画風で作ったかを、画像の下に出す（#111）。画像の入れ物は横に並べる作りなので、入れ物のすぐ後ろに置く
        if (data.image_style) {
          const styleNote = document.createElement("p");
          styleNote.className = "image-style-note";
          styleNote.textContent = `えのふんいき: ${data.image_style}`;
          container.after(styleNote);
        }

        // 既存のダウンロードボタンを削除
        const existingDownloadButton =
          document.querySelector(".download-button");
        if (existingDownloadButton) {
          existingDownloadButton.parentNode.removeChild(existingDownloadButton);
        }

        // 画像ダウンロードボタンを、モーダル画面の「とじる」ボタンの前に追加
        const downloadButton = document.createElement("button");
        downloadButton.textContent = "画像をダウンロード";
        downloadButton.classList.add("download-button", "game-button"); // CSSクラスの追加
        // ダウンロード処理
        downloadButton.addEventListener("click", () => {
          const link = document.createElement("a");
          link.href = imageElement.src;
          const now = new Date();
          const formattedDate = formatDateToNow(now);
          const promptForFilename = data.filename;
          link.download = `word_chain_generated_image_${formattedDate}_(${promptForFilename}).jpg`; // ダウンロード時のファイル名
          document.body.appendChild(link);
          link.click();
          document.body.removeChild(link);
        });
        const closeButton = document.getElementById("close-image-modal");
        closeButton.parentNode.insertBefore(downloadButton, closeButton);

        // 既存の共有ボタンを削除
        const existingShareButton = document.querySelector(".share-button");
        if (existingShareButton) {
          existingShareButton.parentNode.removeChild(existingShareButton);
        }
        // Twitter共有ボタンの設置
        const shareButton = document.createElement("button");
        shareButton.textContent = "X (Twitter) で共有";
        shareButton.classList.add("share-button", "game-button");
        shareButton.style.position = "relative";
        shareButton.addEventListener("click", () => {
          // 単語をテキストとして結合し、エンコード
          const wordsText = shareWords.join("→");
          const appUrl = "https://word-chain-image-generator.onrender.com/";
          const tweetText = encodeURIComponent(
            `［${wordsText}］で画像を作ったよ ${appUrl}`
          );
          const url = `https://twitter.com/intent/tweet?text=${tweetText}&url=${encodeURIComponent(
            data.image_url
          )}&hashtags=しりとり画像ジェネレーター`;
          window.open(url, "_blank"); // 新しいタブでTwitter投稿画面を開く
        });
        closeButton.parentNode.insertBefore(shareButton, closeButton);

        // モーダル画面を閉じたあとも見直せるように、「画像を見る」ボタンを出す
        document.getElementById("show-image-button").hidden = false;
        openImageModal(); // 待っている間に閉じていても、できたら開く
      })
      .catch((error) => {
        stopGeneratingMessage();
        console.error("エラーが発生しました:", error);
        isGenerating = false; // エラーのときは、もう一度押せるようにする
        updateGenerateImageButtonState();
        container.innerHTML = `
      <div class="error-message-container">
        <p class="error-message">${error.message}</p>
        <div class="error-animation">sorry...🙏🏼</div>
      </div>
    `;
        openImageModal();
      });
  }

  document
    .getElementById("generate-image-button")
    .addEventListener("click", function () {
      sendWordsToBackend();
    });

  // 画像を作れるか。単語が 5 つ未満、生成中、生成済み、今日はもう作れない（#74）ときは作れない
  // ゲーム画面とゲーム終了の画面の「画像生成」は、どちらもこの決まりで押せるかを決める（#123）
  function canGenerateImage() {
    return (
      usedWords.length >= MIN_WORDS_FOR_IMAGE &&
      !isGenerating &&
      !isGenerated &&
      remainingCount !== 0
    );
  }

  // ゲーム終了の画面の「画像生成」（#123）。ことばが 5 つ未満で押せないときは、わけを出す
  function updateGameOverGenerateButton() {
    document.getElementById("generate-image-after-game").disabled =
      !canGenerateImage();
    document.getElementById("game-over-note").hidden =
      usedWords.length >= MIN_WORDS_FOR_IMAGE;
  }

  function updateGenerateImageButtonState() {
    const generateImageButton = document.getElementById(
      "generate-image-button"
    );
    if (!canGenerateImage()) {
      generateImageButton.disabled = true; // 押せないときは、ボタンを非活性化
    } else {
      generateImageButton.disabled = false; // 配列に要素がある場合、ボタンを活性化
    }
  }

  function formatDateToNow(date) {
    const yyyy = date.getFullYear();
    const mm = String(date.getMonth() + 1).padStart(2, "0"); // 月は0から始まるため、1を足す
    const dd = String(date.getDate()).padStart(2, "0");
    const hh = String(date.getHours()).padStart(2, "0");
    const min = String(date.getMinutes()).padStart(2, "0");
    return `${yyyy}${mm}${dd}${hh}${min}`;
  }

  // #################################
  //       遊び方表示に関するコード
  // #################################
  // ポップアップ表示/非表示を制御する関数
  function toggleHowToPlayPopup(show) {
    const popup = document.getElementById("how-to-play-popup");
    if (show) {
      popup.style.display = "flex";
    } else {
      popup.style.display = "none";
    }
  }

  // ローマ字対応表ポップアップの表示切替
  function toggleRomajiMapPopup(show) {
    const popup = document.getElementById("romaji-map-popup");
    if (show) {
      popup.style.display = "flex";
      generateRomajiToHiraganaTable();
    } else {
      popup.style.display = "none";
    }
  }

  // ローマ字表を作る（#87）。行は子音、列は母音でそろえる（romaji_table.js）
  function generateRomajiToHiraganaTable() {
    buildRomajiTable(document.getElementById("romaji-to-hiragana-table"));
  }
}
